package auth

import (
	"context"
	"crypto/rand"
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"fmt"
	"log"
	"math/big"
	"regexp"
	"strings"
	"time"

	"chatflow-backend/internal/config"
	"chatflow-backend/internal/sms"
	"chatflow-backend/internal/store"
)

type Service struct {
	cfg       config.Config
	users     UserStore
	tokens    *TokenRepo
	kv        store.KV
	smsSender sms.Verifier
}

func NewService(cfg config.Config, users UserStore, tokens *TokenRepo, kv store.KV, sender sms.Verifier) *Service {
	return &Service{
		cfg:       cfg,
		users:     users,
		tokens:    tokens,
		kv:        kv,
		smsSender: sender,
	}
}

func (s *Service) SendSms(ctx context.Context, phone string, ip string) (SendSmsResponse, error) {
	p, err := normalizePhoneCN(phone)
	if err != nil {
		return SendSmsResponse{}, err
	}

	ipKey := fmt.Sprintf("sms:ip:%s", ip)
	ipCount, err := s.kv.Incr(ctx, ipKey, time.Duration(s.cfg.SmsIPWindowSeconds)*time.Second)
	if err != nil {
		return SendSmsResponse{}, errors.New("system busy, please try again later")
	}
	if int(ipCount) > s.cfg.SmsIPMaxSend {
		return SendSmsResponse{}, errors.New("too many requests, please try again later")
	}

	coolKey := fmt.Sprintf("sms:cooldown:%s", p)
	exists, err := s.kv.Exists(ctx, coolKey)
	if err != nil {
		return SendSmsResponse{}, errors.New("system busy, please try again later")
	}
	if exists {
		return SendSmsResponse{
			Success:           false,
			RetryAfterSeconds: s.cfg.SmsCooldownSeconds,
			Message:           "verification code sent too often, please try again later",
		}, nil
	}

	tokenKey := fmt.Sprintf("sms:token:%s", p)
	attemptKey := fmt.Sprintf("sms:verify_attempts:%s", p)
	if err := s.kv.Set(ctx, coolKey, "1", time.Duration(s.cfg.SmsCooldownSeconds)*time.Second); err != nil {
		return SendSmsResponse{}, errors.New("system busy, please try again later")
	}

	token, err := s.smsSender.SendVerifyCode(ctx, p)
	if err != nil {
		_ = s.kv.Del(ctx, tokenKey)
		_ = s.kv.Del(ctx, coolKey)
		log.Printf("sms send failed phoneLast4=%s err=%v", last4(p), err)
		return SendSmsResponse{}, errors.New("sms send failed, please try again later")
	}
	if err := s.kv.Set(ctx, tokenKey, token, time.Duration(s.cfg.SmsCodeTTLSeconds)*time.Second); err != nil {
		_ = s.kv.Del(ctx, tokenKey)
		_ = s.kv.Del(ctx, coolKey)
		return SendSmsResponse{}, errors.New("system busy, please try again later")
	}
	_ = s.kv.Del(ctx, attemptKey)
	if ok, err := s.kv.Exists(ctx, tokenKey); err != nil {
		log.Printf("sms token existence check failed phoneLast4=%s err=%v", last4(p), err)
	} else {
		log.Printf("sms token saved phoneLast4=%s exists=%v ttlSec=%d", last4(p), ok, s.cfg.SmsCodeTTLSeconds)
	}

	return SendSmsResponse{
		Success:           true,
		RetryAfterSeconds: s.cfg.SmsCooldownSeconds,
		Message:           "verification code sent",
	}, nil
}

func (s *Service) VerifySms(ctx context.Context, phone string, code string) (VerifySmsResponse, error) {
	p, err := normalizePhoneCN(phone)
	if err != nil {
		return VerifySmsResponse{}, err
	}
	c := strings.TrimSpace(code)
	if len(c) < 4 || len(c) > 6 {
		return VerifySmsResponse{}, errors.New("invalid verification code")
	}

	tokenKey := fmt.Sprintf("sms:token:%s", p)
	attemptKey := fmt.Sprintf("sms:verify_attempts:%s", p)
	exists, err := s.kv.Exists(ctx, tokenKey)
	if err != nil || !exists {
		log.Printf("sms verify missing token phoneLast4=%s err=%v", last4(p), err)
		return VerifySmsResponse{}, errors.New("verification code is invalid or expired")
	}
	token, err := s.kv.Get(ctx, tokenKey)
	if err != nil {
		log.Printf("sms verify missing token phoneLast4=%s err=%v", last4(p), err)
		return VerifySmsResponse{}, errors.New("verification code is invalid or expired")
	}

	ok, err := s.smsSender.CheckVerifyCode(ctx, p, c, token)
	if err != nil {
		log.Printf("sms verify provider error phoneLast4=%s err=%v", last4(p), err)
		return VerifySmsResponse{}, errors.New("system busy, please try again later")
	}
	if !ok {
		log.Printf("sms verify token mismatch phoneLast4=%s", last4(p))
		attempts, incErr := s.kv.Incr(ctx, attemptKey, time.Duration(s.cfg.SmsCodeTTLSeconds)*time.Second)
		if incErr != nil {
			return VerifySmsResponse{}, errors.New("system busy, please try again later")
		}
		maxAttempts := s.cfg.SmsVerifyMaxAttempts
		if maxAttempts <= 0 {
			maxAttempts = 5
		}
		if attempts >= int64(maxAttempts) {
			_ = s.kv.Del(ctx, tokenKey)
			_ = s.kv.Del(ctx, attemptKey)
		}
		return VerifySmsResponse{}, errors.New("verification code is invalid or expired")
	}
	_ = s.kv.Del(ctx, tokenKey)
	_ = s.kv.Del(ctx, attemptKey)

	userID, err := s.users.UpsertByPhone(ctx, p)
	if err != nil {
		log.Printf("sms verify upsert failed phoneLast4=%s err=%v", last4(p), err)
		return VerifySmsResponse{}, errors.New("login failed, please try again later")
	}
	log.Printf("sms verify upsert ok phoneLast4=%s userID=%d", last4(p), userID)

	accessTTL := time.Duration(s.cfg.AccessTokenTTLMin) * time.Minute
	refreshTTL := time.Duration(s.cfg.RefreshTokenTTLDays) * 24 * time.Hour

	accessToken, expiresAt, err := s.tokens.NewAccessToken(userID, accessTTL)
	if err != nil {
		log.Printf("sms verify access token failed phoneLast4=%s userID=%d err=%v", last4(p), userID, err)
		return VerifySmsResponse{}, errors.New("login failed, please try again later")
	}
	log.Printf("sms verify access token ok phoneLast4=%s userID=%d", last4(p), userID)

	refreshToken, refreshHash := newRefreshToken(s.cfg.JWTSecret)
	if err := s.tokens.StoreRefreshToken(ctx, userID, refreshHash, time.Now().Add(refreshTTL)); err != nil {
		log.Printf("sms verify refresh token store failed phoneLast4=%s userID=%d err=%v", last4(p), userID, err)
		return VerifySmsResponse{}, errors.New("login failed, please try again later")
	}
	log.Printf("sms verify refresh token ok phoneLast4=%s userID=%d", last4(p), userID)

	return VerifySmsResponse{
		AccessToken:  accessToken,
		RefreshToken: refreshToken,
		UserID:       fmt.Sprintf("%d", userID),
		ExpiresAt:    expiresAt.UTC(),
	}, nil
}

func (s *Service) Refresh(ctx context.Context, refreshToken string) (RefreshResponse, error) {
	rt := strings.TrimSpace(refreshToken)
	if rt == "" {
		return RefreshResponse{}, errors.New("refreshToken cannot be empty")
	}

	hash := hashRefreshToken(s.cfg.JWTSecret, rt)
	userID, ok, err := s.tokens.ConsumeRefreshToken(ctx, hash)
	if err != nil {
		return RefreshResponse{}, errors.New("refresh failed, please try again later")
	}
	if !ok {
		return RefreshResponse{}, errors.New("login session expired, please sign in again")
	}

	accessTTL := time.Duration(s.cfg.AccessTokenTTLMin) * time.Minute
	refreshTTL := time.Duration(s.cfg.RefreshTokenTTLDays) * 24 * time.Hour

	accessToken, expiresAt, err := s.tokens.NewAccessToken(userID, accessTTL)
	if err != nil {
		return RefreshResponse{}, errors.New("refresh failed, please try again later")
	}

	newRT, newHash := newRefreshToken(s.cfg.JWTSecret)
	if err := s.tokens.StoreRefreshToken(ctx, userID, newHash, time.Now().Add(refreshTTL)); err != nil {
		return RefreshResponse{}, errors.New("refresh failed, please try again later")
	}

	return RefreshResponse{
		AccessToken:  accessToken,
		RefreshToken: newRT,
		ExpiresAt:    expiresAt.UTC(),
	}, nil
}

func (s *Service) Logout(ctx context.Context, accessToken string, refreshToken string) error {
	rt := strings.TrimSpace(refreshToken)
	if rt == "" {
		return errors.New("refreshToken cannot be empty")
	}
	hash := hashRefreshToken(s.cfg.JWTSecret, rt)
	_ = s.tokens.RevokeRefreshToken(ctx, hash)
	_ = accessToken // MVP: access tokens are not deny-listed yet.
	return nil
}

var cnPhoneRe = regexp.MustCompile(`^1\d{10}$`)

func normalizePhoneCN(phone string) (string, error) {
	p := strings.TrimSpace(phone)
	p = strings.TrimPrefix(p, "+")
	if strings.HasPrefix(p, "86") {
		p = strings.TrimPrefix(p, "86")
	}
	p = strings.TrimSpace(p)
	if !cnPhoneRe.MatchString(p) {
		return "", errors.New("invalid mainland China phone number")
	}
	return p, nil
}

func randomDigits(n int) string {
	max := big.NewInt(1)
	for i := 0; i < n; i++ {
		max.Mul(max, big.NewInt(10))
	}
	x, _ := rand.Int(rand.Reader, max)
	format := fmt.Sprintf("%%0%dd", n)
	return fmt.Sprintf(format, x.Int64())
}

func newRefreshToken(secret string) (string, string) {
	b := make([]byte, 32)
	_, _ = rand.Read(b)
	token := hex.EncodeToString(b)
	return token, hashRefreshToken(secret, token)
}

func hashRefreshToken(secret string, token string) string {
	sum := sha256.Sum256([]byte(secret + ":" + token))
	return hex.EncodeToString(sum[:])
}

func last4(phone string) string {
	p := strings.TrimSpace(phone)
	if len(p) <= 4 {
		return p
	}
	return p[len(p)-4:]
}
