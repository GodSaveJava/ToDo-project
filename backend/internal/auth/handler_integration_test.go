package auth

import (
	"bytes"
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strconv"
	"testing"
	"time"

	"chatflow-backend/internal/config"
	"chatflow-backend/internal/sms"
	"chatflow-backend/internal/store"

	"github.com/gin-gonic/gin"
)

func TestAuthHandlers_SendVerifyRefreshLogout(t *testing.T) {
	t.Parallel()
	gin.SetMode(gin.TestMode)

	r, kv, cfg := newTestAuthRouter(t)

	phone := "13622672470"
	normalized, err := normalizePhoneCN(phone)
	if err != nil {
		t.Fatalf("normalizePhoneCN err=%v", err)
	}

	// send
	{
		reqBody := mustJSON(t, SendSmsRequest{Phone: phone})
		req := httptest.NewRequest(http.MethodPost, "/v1/auth/sms/send", bytes.NewReader(reqBody))
		req.Header.Set("Content-Type", "application/json")
		req.Header.Set("X-Forwarded-For", "127.0.0.1")
		rr := httptest.NewRecorder()
		r.ServeHTTP(rr, req)
		if rr.Code != http.StatusOK {
			t.Fatalf("send expected 200 got=%d body=%s", rr.Code, rr.Body.String())
		}
		var resp SendSmsResponse
		mustUnmarshal(t, rr.Body.Bytes(), &resp)
		if !resp.Success {
			t.Fatalf("send expected success=true got=%+v", resp)
		}
		if resp.RetryAfterSeconds != cfg.SmsCooldownSeconds {
			t.Fatalf("send expected retryAfterSeconds=%d got=%d", cfg.SmsCooldownSeconds, resp.RetryAfterSeconds)
		}
	}

	// fetch mock token (the code) from KV for verify
	tokenKey := "sms:token:" + normalized
	token, err := kv.Get(context.Background(), tokenKey)
	if err != nil || token == "" {
		t.Fatalf("expected token in kv, err=%v token=%q", err, token)
	}

	// verify
	var accessToken string
	var refreshToken string
	{
		reqBody := mustJSON(t, VerifySmsRequest{Phone: phone, Code: token})
		req := httptest.NewRequest(http.MethodPost, "/v1/auth/sms/verify", bytes.NewReader(reqBody))
		req.Header.Set("Content-Type", "application/json")
		rr := httptest.NewRecorder()
		r.ServeHTTP(rr, req)
		if rr.Code != http.StatusOK {
			t.Fatalf("verify expected 200 got=%d body=%s", rr.Code, rr.Body.String())
		}
		var resp VerifySmsResponse
		mustUnmarshal(t, rr.Body.Bytes(), &resp)
		if resp.AccessToken == "" || resp.RefreshToken == "" || resp.UserID == "" {
			t.Fatalf("verify expected tokens/userId, got=%+v", resp)
		}
		if time.Until(resp.ExpiresAt) <= 0 {
			t.Fatalf("verify expected future expiresAt, got=%v", resp.ExpiresAt)
		}
		accessToken = resp.AccessToken
		refreshToken = resp.RefreshToken
	}

	// refresh rotates refresh token
	var refreshToken2 string
	{
		reqBody := mustJSON(t, RefreshRequest{RefreshToken: refreshToken})
		req := httptest.NewRequest(http.MethodPost, "/v1/auth/refresh", bytes.NewReader(reqBody))
		req.Header.Set("Content-Type", "application/json")
		rr := httptest.NewRecorder()
		r.ServeHTTP(rr, req)
		if rr.Code != http.StatusOK {
			t.Fatalf("refresh expected 200 got=%d body=%s", rr.Code, rr.Body.String())
		}
		var resp RefreshResponse
		mustUnmarshal(t, rr.Body.Bytes(), &resp)
		if resp.AccessToken == "" || resp.RefreshToken == "" {
			t.Fatalf("refresh expected tokens, got=%+v", resp)
		}
		if resp.RefreshToken == refreshToken {
			t.Fatalf("refresh expected refresh token rotation")
		}
		refreshToken2 = resp.RefreshToken
	}

	// old refresh token should now be invalid
	{
		reqBody := mustJSON(t, RefreshRequest{RefreshToken: refreshToken})
		req := httptest.NewRequest(http.MethodPost, "/v1/auth/refresh", bytes.NewReader(reqBody))
		req.Header.Set("Content-Type", "application/json")
		rr := httptest.NewRecorder()
		r.ServeHTTP(rr, req)
		if rr.Code != http.StatusBadRequest {
			t.Fatalf("refresh(old) expected 400 got=%d body=%s", rr.Code, rr.Body.String())
		}
	}

	// logout revokes refresh token
	{
		reqBody := mustJSON(t, LogoutRequest{RefreshToken: refreshToken2})
		req := httptest.NewRequest(http.MethodPost, "/v1/auth/logout", bytes.NewReader(reqBody))
		req.Header.Set("Content-Type", "application/json")
		req.Header.Set("Authorization", "Bearer "+accessToken)
		rr := httptest.NewRecorder()
		r.ServeHTTP(rr, req)
		if rr.Code != http.StatusOK {
			t.Fatalf("logout expected 200 got=%d body=%s", rr.Code, rr.Body.String())
		}
	}

	// refresh after logout should fail
	{
		reqBody := mustJSON(t, RefreshRequest{RefreshToken: refreshToken2})
		req := httptest.NewRequest(http.MethodPost, "/v1/auth/refresh", bytes.NewReader(reqBody))
		req.Header.Set("Content-Type", "application/json")
		rr := httptest.NewRecorder()
		r.ServeHTTP(rr, req)
		if rr.Code != http.StatusBadRequest {
			t.Fatalf("refresh(after logout) expected 400 got=%d body=%s", rr.Code, rr.Body.String())
		}
	}
}

func TestAuthHandlers_InvalidInputs(t *testing.T) {
	t.Parallel()
	gin.SetMode(gin.TestMode)

	r, _, _ := newTestAuthRouter(t)

	// invalid phone for send
	{
		reqBody := mustJSON(t, SendSmsRequest{Phone: "abc"})
		req := httptest.NewRequest(http.MethodPost, "/v1/auth/sms/send", bytes.NewReader(reqBody))
		req.Header.Set("Content-Type", "application/json")
		rr := httptest.NewRecorder()
		r.ServeHTTP(rr, req)
		if rr.Code != http.StatusBadRequest {
			t.Fatalf("send(invalid phone) expected 400 got=%d body=%s", rr.Code, rr.Body.String())
		}
	}

	// empty refresh token
	{
		reqBody := mustJSON(t, RefreshRequest{RefreshToken: ""})
		req := httptest.NewRequest(http.MethodPost, "/v1/auth/refresh", bytes.NewReader(reqBody))
		req.Header.Set("Content-Type", "application/json")
		rr := httptest.NewRecorder()
		r.ServeHTTP(rr, req)
		if rr.Code != http.StatusBadRequest {
			t.Fatalf("refresh(empty) expected 400 got=%d body=%s", rr.Code, rr.Body.String())
		}
	}

	// logout missing refresh token
	{
		accessToken := newTestAccessToken(t)
		reqBody := mustJSON(t, LogoutRequest{RefreshToken: ""})
		req := httptest.NewRequest(http.MethodPost, "/v1/auth/logout", bytes.NewReader(reqBody))
		req.Header.Set("Content-Type", "application/json")
		req.Header.Set("Authorization", "Bearer "+accessToken)
		rr := httptest.NewRecorder()
		r.ServeHTTP(rr, req)
		if rr.Code != http.StatusBadRequest {
			t.Fatalf("logout(empty) expected 400 got=%d body=%s", rr.Code, rr.Body.String())
		}
	}
}

func TestAuthHandlers_LogoutRejectsMalformedAuthorization(t *testing.T) {
	t.Parallel()
	gin.SetMode(gin.TestMode)

	r, _, _ := newTestAuthRouter(t)
	tests := []struct {
		name   string
		header string
	}{
		{name: "missing", header: ""},
		{name: "bare", header: "token"},
		{name: "no space", header: "Bearerabc"},
		{name: "empty bearer", header: "Bearer "},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			reqBody := mustJSON(t, LogoutRequest{RefreshToken: "refresh"})
			req := httptest.NewRequest(http.MethodPost, "/v1/auth/logout", bytes.NewReader(reqBody))
			req.Header.Set("Content-Type", "application/json")
			if tt.header != "" {
				req.Header.Set("Authorization", tt.header)
			}
			rr := httptest.NewRecorder()
			r.ServeHTTP(rr, req)
			if rr.Code != http.StatusUnauthorized {
				t.Fatalf("expected 401 got=%d body=%s", rr.Code, rr.Body.String())
			}
		})
	}
}

func newTestAccessToken(t *testing.T) string {
	t.Helper()
	tokens := NewTokenRepo("test-secret", NewMemoryRefreshTokenStore())
	accessToken, _, err := tokens.NewAccessToken(1, time.Hour)
	if err != nil {
		t.Fatalf("new access token err=%v", err)
	}
	return accessToken
}

func TestAuthHandlers_SendSmsIgnoresSpoofedForwardedFor(t *testing.T) {
	t.Parallel()
	gin.SetMode(gin.TestMode)

	r, _, _ := newTestAuthRouterWithConfig(t, func(cfg *config.Config) {
		cfg.SmsIPMaxSend = 2
		cfg.SmsCooldownSeconds = 60
	})

	phones := []string{"13622672470", "13622672471", "13622672472"}
	for i, phone := range phones {
		reqBody := mustJSON(t, SendSmsRequest{Phone: phone})
		req := httptest.NewRequest(http.MethodPost, "/v1/auth/sms/send", bytes.NewReader(reqBody))
		req.Header.Set("Content-Type", "application/json")
		req.Header.Set("X-Forwarded-For", "203.0.113."+strconv.Itoa(i+10))
		rr := httptest.NewRecorder()
		r.ServeHTTP(rr, req)

		if i < 2 && rr.Code != http.StatusOK {
			t.Fatalf("send %d expected 200 got=%d body=%s", i+1, rr.Code, rr.Body.String())
		}
		if i == 2 && rr.Code != http.StatusBadRequest {
			t.Fatalf("third send expected rate limit despite spoofed XFF, got=%d body=%s", rr.Code, rr.Body.String())
		}
	}
}
func newTestAuthRouter(t *testing.T) (*gin.Engine, *store.Memory, config.Config) {
	return newTestAuthRouterWithConfig(t, nil)
}

func newTestAuthRouterWithConfig(t *testing.T, mutate func(*config.Config)) (*gin.Engine, *store.Memory, config.Config) {
	t.Helper()
	cfg := config.Config{
		Port:                  8080,
		StorageMode:           "memory",
		MySQLDSN:              "",
		RedisAddr:             "",
		RedisPassword:         "",
		RedisDB:               0,
		JWTSecret:             "test-secret",
		AccessTokenTTLMin:     30,
		RefreshTokenTTLDays:   30,
		AsrMode:               "mock",
		TencentAsrAppID:       "",
		SmsCooldownSeconds:    1,
		SmsCodeTTLSeconds:     60,
		SmsIPWindowSeconds:    60,
		SmsIPMaxSend:          20,
		SmsMode:               "mock",
		TencentSecretID:       "",
		TencentSecretKey:      "",
		AliyunAccessKeyID:     "",
		AliyunAccessKeySecret: "",
		AliyunSmsSignName:     "",
		AliyunSmsTemplateCode: "",
		AliyunSmsRegion:       "",
		AliyunPnvsSchemeName:  "",
		TrustedProxiesRaw:     "none",
	}
	if mutate != nil {
		mutate(&cfg)
	}
	kv := store.NewMemory()
	users := NewMemoryUserStore()
	refresh := NewMemoryRefreshTokenStore()
	tokens := NewTokenRepo(cfg.JWTSecret, refresh)
	svc := NewService(cfg, users, tokens, kv, sms.NewMockSender())
	h := NewHandler(svc)

	r := gin.New()
	_ = r.SetTrustedProxies(nil)
	v1 := r.Group("/v1")
	{
		a := v1.Group("/auth")
		{
			a.POST("/sms/send", h.SendSms)
			a.POST("/sms/verify", h.VerifySms)
			a.POST("/refresh", h.Refresh)
			a.POST("/logout", h.Logout)
		}
	}
	return r, kv, cfg
}

func mustJSON(t *testing.T, v any) []byte {
	t.Helper()
	b, err := json.Marshal(v)
	if err != nil {
		t.Fatalf("json marshal err=%v", err)
	}
	return b
}

func mustUnmarshal(t *testing.T, b []byte, v any) {
	t.Helper()
	if err := json.Unmarshal(b, v); err != nil {
		t.Fatalf("json unmarshal err=%v body=%s", err, string(b))
	}
}
