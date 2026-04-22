package auth

import (
	"context"
	"errors"
	"testing"
	"time"

	"chatflow-backend/internal/config"
	"chatflow-backend/internal/store"
)

type captureVerifier struct {
	fail bool
}

func (v captureVerifier) SendVerifyCode(ctx context.Context, phone string) (string, error) {
	_ = ctx
	_ = phone
	if v.fail {
		return "", errors.New("send failed")
	}
	return "123456", nil
}

func (v captureVerifier) CheckVerifyCode(ctx context.Context, phone string, code string, token string) (bool, error) {
	_ = ctx
	_ = phone
	return code == token, nil
}

func newTestService(t *testing.T, verifierFail bool) (*Service, *store.Memory, config.Config) {
	t.Helper()
	cfg := config.Config{
		Port:                8080,
		StorageMode:         "memory",
		JWTSecret:           "test-secret",
		AccessTokenTTLMin:   30,
		RefreshTokenTTLDays: 30,
		SmsCooldownSeconds:  2,
		SmsCodeTTLSeconds:   60,
		SmsIPWindowSeconds:  60,
		SmsIPMaxSend:        3,
		SmsMode:             "mock",
	}
	kv := store.NewMemory()
	users := NewMemoryUserStore()
	refresh := NewMemoryRefreshTokenStore()
	tokens := NewTokenRepo(cfg.JWTSecret, refresh)

	svc := NewService(cfg, users, tokens, kv, captureVerifier{fail: verifierFail})
	return svc, kv, cfg
}

func TestSendSms_InvalidPhoneRejected(t *testing.T) {
	svc, _, _ := newTestService(t, false)
	_, err := svc.SendSms(context.Background(), "abc", "127.0.0.1")
	if err == nil {
		t.Fatalf("expected error")
	}
}

func TestSendSms_CooldownBlocksSecondSend(t *testing.T) {
	svc, _, cfg := newTestService(t, false)

	resp, err := svc.SendSms(context.Background(), "13622672470", "127.0.0.1")
	if err != nil || !resp.Success {
		t.Fatalf("expected success, err=%v resp=%+v", err, resp)
	}

	resp2, err := svc.SendSms(context.Background(), "13622672470", "127.0.0.1")
	if err != nil {
		t.Fatalf("expected no error, got %v", err)
	}
	if resp2.Success {
		t.Fatalf("expected cooldown response success=false")
	}
	if resp2.RetryAfterSeconds != cfg.SmsCooldownSeconds {
		t.Fatalf("expected retryAfterSeconds=%d got=%d", cfg.SmsCooldownSeconds, resp2.RetryAfterSeconds)
	}

	time.Sleep(3 * time.Second)
	resp3, err := svc.SendSms(context.Background(), "13622672470", "127.0.0.1")
	if err != nil || !resp3.Success {
		t.Fatalf("expected success after cooldown, err=%v resp=%+v", err, resp3)
	}
}

func TestSendSms_RollbackWhenVerifierFails(t *testing.T) {
	svc, kv, _ := newTestService(t, true)

	_, err := svc.SendSms(context.Background(), "13622672470", "127.0.0.1")
	if err == nil {
		t.Fatalf("expected error")
	}

	p, err := normalizePhoneCN("13622672470")
	if err != nil {
		t.Fatalf("normalizePhoneCN err=%v", err)
	}

	tokenKey := "sms:token:" + p
	coolKey := "sms:cooldown:" + p

	if ok, _ := kv.Exists(context.Background(), tokenKey); ok {
		t.Fatalf("expected tokenKey rolled back")
	}
	if ok, _ := kv.Exists(context.Background(), coolKey); ok {
		t.Fatalf("expected coolKey rolled back")
	}
}

func TestVerifySms_UsesVerifierAndClearsToken(t *testing.T) {
	svc, kv, _ := newTestService(t, false)

	_, err := svc.SendSms(context.Background(), "13622672470", "127.0.0.1")
	if err != nil {
		t.Fatalf("send sms err=%v", err)
	}

	_, err = svc.VerifySms(context.Background(), "13622672470", "123456")
	if err != nil {
		t.Fatalf("verify err=%v", err)
	}

	p, _ := normalizePhoneCN("13622672470")
	tokenKey := "sms:token:" + p
	if ok, _ := kv.Exists(context.Background(), tokenKey); ok {
		t.Fatalf("expected token cleared after verify")
	}
}
