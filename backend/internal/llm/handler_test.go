package llm

import (
	"bytes"
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"chatflow-backend/internal/auth"
	"chatflow-backend/internal/config"

	"github.com/gin-gonic/gin"
)

type fakeClient struct {
	lastModel string
}

func (f *fakeClient) Chat(ctx context.Context, model string, messages []Message, temperature float64) (string, error) {
	_ = ctx
	_ = messages
	_ = temperature
	f.lastModel = model
	return "ok", nil
}

func TestChatCompletions_RequiresAuth(t *testing.T) {
	gin.SetMode(gin.TestMode)

	h, _ := newTestHandler(t)
	r := gin.New()
	r.POST("/v1/chat/completions", h.ChatCompletions)

	reqBody, _ := json.Marshal(ChatRequest{Messages: []Message{{Role: "user", Content: "hi"}}})
	req := httptest.NewRequest(http.MethodPost, "/v1/chat/completions", bytes.NewReader(reqBody))
	req.Header.Set("Content-Type", "application/json")
	rr := httptest.NewRecorder()
	r.ServeHTTP(rr, req)

	if rr.Code != http.StatusUnauthorized {
		t.Fatalf("expected 401 got=%d body=%s", rr.Code, rr.Body.String())
	}
}

func TestChatCompletions_Success(t *testing.T) {
	gin.SetMode(gin.TestMode)

	h, repo := newTestHandler(t)
	r := gin.New()
	r.POST("/v1/chat/completions", h.ChatCompletions)

	access, _, err := repo.NewAccessToken(1, 5*time.Minute)
	if err != nil {
		t.Fatalf("NewAccessToken err=%v", err)
	}

	reqBody, _ := json.Marshal(ChatRequest{
		Messages: []Message{{Role: "user", Content: "hi"}},
	})
	req := httptest.NewRequest(http.MethodPost, "/v1/chat/completions", bytes.NewReader(reqBody))
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Authorization", "Bearer "+access)
	rr := httptest.NewRecorder()
	r.ServeHTTP(rr, req)

	if rr.Code != http.StatusOK {
		t.Fatalf("expected 200 got=%d body=%s", rr.Code, rr.Body.String())
	}
}

func newTestHandler(t *testing.T) (*Handler, *auth.TokenRepo) {
	t.Helper()

	cfg := config.Config{
		JWTSecret: "test-secret",
		LlmMode:   "bailian",
		LlmModel:  "qwen-plus-character",
	}
	refresh := auth.NewMemoryRefreshTokenStore()
	tokenRepo := auth.NewTokenRepo(cfg.JWTSecret, refresh)

	fc := &fakeClient{}
	s := &Service{cfg: cfg, client: fc}
	return NewHandler(s, tokenRepo), tokenRepo
}
