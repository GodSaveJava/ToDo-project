package coaching

import (
	"bytes"
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"

	"chatflow-backend/internal/auth"
	"chatflow-backend/internal/config"
	"chatflow-backend/internal/data"
	"chatflow-backend/internal/sms"
	"chatflow-backend/internal/store"

	"github.com/gin-gonic/gin"
)

func TestCoachingHandlers_ProfileAnalyzeSummary(t *testing.T) {
	t.Parallel()
	gin.SetMode(gin.TestMode)

	r, kv, taskStore, tokenRepo := newTestRouter(t)
	access := signInAndGetAccessToken(t, r, kv)

	{
		body := mustJSON(t, map[string]any{
			"tone":              "calm",
			"coachingIntensity": "focused",
			"nudgeFrequency":    3,
		})
		req := httptest.NewRequest(http.MethodPut, "/v1/coaching/profile", bytes.NewReader(body))
		req.Header.Set("Content-Type", "application/json")
		req.Header.Set("Authorization", "Bearer "+access)
		rr := httptest.NewRecorder()
		r.ServeHTTP(rr, req)
		if rr.Code != http.StatusOK {
			t.Fatalf("save profile expected 200 got=%d body=%s", rr.Code, rr.Body.String())
		}
	}

	{
		req := httptest.NewRequest(http.MethodGet, "/v1/coaching/profile", nil)
		req.Header.Set("Authorization", "Bearer "+access)
		rr := httptest.NewRecorder()
		r.ServeHTTP(rr, req)
		if rr.Code != http.StatusOK {
			t.Fatalf("get profile expected 200 got=%d body=%s", rr.Code, rr.Body.String())
		}
	}

	for i := 1; i <= 3; i++ {
		body := mustJSON(t, map[string]any{"input": "我想刷手机，等会做"})
		req := httptest.NewRequest(http.MethodPost, "/v1/coaching/analyze", bytes.NewReader(body))
		req.Header.Set("Content-Type", "application/json")
		req.Header.Set("Authorization", "Bearer "+access)
		rr := httptest.NewRecorder()
		r.ServeHTTP(rr, req)
		if rr.Code != http.StatusOK {
			t.Fatalf("analyze expected 200 got=%d body=%s", rr.Code, rr.Body.String())
		}
		if !bytes.Contains(rr.Body.Bytes(), []byte("\"actions\"")) {
			t.Fatalf("analyze should include actions body=%s", rr.Body.String())
		}
		if !bytes.Contains(rr.Body.Bytes(), []byte("\"reply\"")) {
			t.Fatalf("analyze should include reply body=%s", rr.Body.String())
		}
		if !bytes.Contains(rr.Body.Bytes(), []byte("\"stage\"")) {
			t.Fatalf("analyze should include stage body=%s", rr.Body.String())
		}
		if !bytes.Contains(rr.Body.Bytes(), []byte("\"focusGoal\"")) {
			t.Fatalf("analyze should include focusGoal body=%s", rr.Body.String())
		}
		if i < 3 && bytes.Contains(rr.Body.Bytes(), []byte("soft_nudge")) {
			t.Fatalf("analyze call %d should not emit nudge", i)
		}
		if i == 3 && !bytes.Contains(rr.Body.Bytes(), []byte("soft_nudge")) {
			t.Fatalf("analyze call 3 should emit soft_nudge body=%s", rr.Body.String())
		}
	}

	userID, ok, err := tokenRepo.ParseAccessToken(access)
	if err != nil || !ok {
		t.Fatalf("parse access failed err=%v", err)
	}
	created, err := taskStore.Create(context.Background(), userID, "整理桌面")
	if err != nil {
		t.Fatal(err)
	}
	done := true
	if _, err := taskStore.Update(context.Background(), userID, created.ID, nil, &done); err != nil {
		t.Fatal(err)
	}

	{
		req := httptest.NewRequest(http.MethodGet, "/v1/coaching/done-summary", nil)
		req.Header.Set("Authorization", "Bearer "+access)
		rr := httptest.NewRecorder()
		r.ServeHTTP(rr, req)
		if rr.Code != http.StatusOK {
			t.Fatalf("done summary expected 200 got=%d body=%s", rr.Code, rr.Body.String())
		}
		if !bytes.Contains(rr.Body.Bytes(), []byte("summary")) {
			t.Fatalf("done summary missing summary body=%s", rr.Body.String())
		}
	}
}

func TestCoachingAnalyze_PlanLockRoundTrip(t *testing.T) {
	t.Parallel()
	gin.SetMode(gin.TestMode)

	r, kv, _, _ := newTestRouter(t)
	access := signInAndGetAccessToken(t, r, kv)

	body := mustJSON(t, map[string]any{
		"input":      "启动阶段",
		"planLocked": true,
	})
	req := httptest.NewRequest(http.MethodPost, "/v1/coaching/analyze", bytes.NewReader(body))
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Authorization", "Bearer "+access)
	rr := httptest.NewRecorder()
	r.ServeHTTP(rr, req)
	if rr.Code != http.StatusOK {
		t.Fatalf("analyze expected 200 got=%d body=%s", rr.Code, rr.Body.String())
	}
	if !bytes.Contains(rr.Body.Bytes(), []byte("\"planLocked\":true")) {
		t.Fatalf("expected analyze response to preserve plan lock body=%s", rr.Body.String())
	}
	if bytes.Contains(rr.Body.Bytes(), []byte("join_plan")) {
		t.Fatalf("expected preserved plan lock to suppress join_plan body=%s", rr.Body.String())
	}
}

func TestCoachingHandlers_Unauthorized(t *testing.T) {
	t.Parallel()
	gin.SetMode(gin.TestMode)
	r, _, _, _ := newTestRouter(t)

	req := httptest.NewRequest(http.MethodGet, "/v1/coaching/profile", nil)
	rr := httptest.NewRecorder()
	r.ServeHTTP(rr, req)
	if rr.Code != http.StatusUnauthorized {
		t.Fatalf("expected 401 got=%d body=%s", rr.Code, rr.Body.String())
	}
}

func newTestRouter(t *testing.T) (*gin.Engine, *store.Memory, *data.MemoryTaskStore, *auth.TokenRepo) {
	t.Helper()
	cfg := config.Config{
		JWTSecret:           "test-secret",
		AccessTokenTTLMin:   30,
		RefreshTokenTTLDays: 30,
		SmsCooldownSeconds:  1,
		SmsCodeTTLSeconds:   60,
		SmsIPWindowSeconds:  60,
		SmsIPMaxSend:        20,
		SmsMode:             "mock",
	}
	kv := store.NewMemory()
	users := auth.NewMemoryUserStore()
	refresh := auth.NewMemoryRefreshTokenStore()
	tokenRepo := auth.NewTokenRepo(cfg.JWTSecret, refresh)
	authSvc := auth.NewService(cfg, users, tokenRepo, kv, sms.NewMockSender())
	authHandler := auth.NewHandler(authSvc)
	taskStore := data.NewMemoryTaskStore()
	coachingSvc := NewService(kv, taskStore, nil)
	coachingHandler := NewHandler(coachingSvc, tokenRepo)

	r := gin.New()
	v1 := r.Group("/v1")
	{
		a := v1.Group("/auth")
		{
			a.POST("/sms/send", authHandler.SendSms)
			a.POST("/sms/verify", authHandler.VerifySms)
		}
		c := v1.Group("/coaching")
		{
			c.GET("/profile", coachingHandler.GetProfile)
			c.PUT("/profile", coachingHandler.SaveProfile)
			c.POST("/analyze", coachingHandler.Analyze)
			c.GET("/done-summary", coachingHandler.DoneSummary)
		}
	}
	return r, kv, taskStore, tokenRepo
}

func signInAndGetAccessToken(t *testing.T, r *gin.Engine, kv *store.Memory) string {
	t.Helper()
	phone := "13622672470"

	sendBody := mustJSON(t, map[string]any{"phone": phone})
	sendReq := httptest.NewRequest(http.MethodPost, "/v1/auth/sms/send", bytes.NewReader(sendBody))
	sendReq.Header.Set("Content-Type", "application/json")
	sendReq.Header.Set("X-Forwarded-For", "127.0.0.1")
	sendRec := httptest.NewRecorder()
	r.ServeHTTP(sendRec, sendReq)
	if sendRec.Code != http.StatusOK {
		t.Fatalf("send expected 200 got=%d body=%s", sendRec.Code, sendRec.Body.String())
	}

	token, err := kv.Get(context.Background(), "sms:token:13622672470")
	if err != nil || token == "" {
		t.Fatalf("expected mock token err=%v token=%q", err, token)
	}

	verifyBody := mustJSON(t, map[string]any{"phone": phone, "code": token})
	verifyReq := httptest.NewRequest(http.MethodPost, "/v1/auth/sms/verify", bytes.NewReader(verifyBody))
	verifyReq.Header.Set("Content-Type", "application/json")
	verifyRec := httptest.NewRecorder()
	r.ServeHTTP(verifyRec, verifyReq)
	if verifyRec.Code != http.StatusOK {
		t.Fatalf("verify expected 200 got=%d body=%s", verifyRec.Code, verifyRec.Body.String())
	}
	var parsed struct {
		AccessToken string `json:"accessToken"`
	}
	mustUnmarshal(t, verifyRec.Body.Bytes(), &parsed)
	if parsed.AccessToken == "" {
		t.Fatalf("missing access token")
	}
	return parsed.AccessToken
}

func mustJSON(t *testing.T, v any) []byte {
	t.Helper()
	b, err := json.Marshal(v)
	if err != nil {
		t.Fatalf("marshal err=%v", err)
	}
	return b
}

func mustUnmarshal(t *testing.T, b []byte, v any) {
	t.Helper()
	if err := json.Unmarshal(b, v); err != nil {
		t.Fatalf("unmarshal err=%v body=%s", err, string(b))
	}
}
