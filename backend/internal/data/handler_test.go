package data

import (
	"bytes"
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"chatflow-backend/internal/auth"

	"github.com/gin-gonic/gin"
)

func TestTaskHandlersValidateTitleAndPatchBody(t *testing.T) {
	t.Parallel()
	gin.SetMode(gin.TestMode)

	r, token := newDataTestRouter(t)

	tests := []struct {
		name   string
		method string
		path   string
		body   string
	}{
		{name: "post trimmed empty title", method: http.MethodPost, path: "/v1/tasks", body: `{"title":"   "}`},
		{name: "post title too long", method: http.MethodPost, path: "/v1/tasks", body: `{"title":"` + strings.Repeat("a", 256) + `"}`},
		{name: "patch empty object", method: http.MethodPatch, path: "/v1/tasks/1", body: `{}`},
		{name: "patch empty body", method: http.MethodPatch, path: "/v1/tasks/1", body: ``},
		{name: "patch trimmed empty title", method: http.MethodPatch, path: "/v1/tasks/1", body: `{"title":"   "}`},
		{name: "patch title too long", method: http.MethodPatch, path: "/v1/tasks/1", body: `{"title":"` + strings.Repeat("a", 256) + `"}`},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			req := httptest.NewRequest(tt.method, tt.path, bytes.NewReader([]byte(tt.body)))
			req.Header.Set("Content-Type", "application/json")
			req.Header.Set("Authorization", "Bearer "+token)
			rr := httptest.NewRecorder()
			r.ServeHTTP(rr, req)
			if rr.Code != http.StatusBadRequest {
				t.Fatalf("expected 400 got=%d body=%s", rr.Code, rr.Body.String())
			}
		})
	}
}

func TestTaskHandlersTrimTitle(t *testing.T) {
	t.Parallel()
	gin.SetMode(gin.TestMode)

	r, token := newDataTestRouter(t)

	req := httptest.NewRequest(http.MethodPost, "/v1/tasks", bytes.NewReader([]byte(`{"title":"  hello  "}`)))
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Authorization", "Bearer "+token)
	rr := httptest.NewRecorder()
	r.ServeHTTP(rr, req)
	if rr.Code != http.StatusOK {
		t.Fatalf("expected 200 got=%d body=%s", rr.Code, rr.Body.String())
	}

	var resp struct {
		Task Task `json:"task"`
	}
	if err := json.Unmarshal(rr.Body.Bytes(), &resp); err != nil {
		t.Fatalf("unmarshal err=%v body=%s", err, rr.Body.String())
	}
	if resp.Task.Title != "hello" {
		t.Fatalf("title = %q, want trimmed", resp.Task.Title)
	}
}

func TestMemoryChatStoreLatestLimitAscending(t *testing.T) {
	t.Parallel()

	store := NewMemoryChatStore()
	userID := uint64(42)
	base := time.Date(2026, 7, 6, 12, 0, 0, 0, time.UTC)
	for i := 0; i < 5; i++ {
		ts := base.Add(time.Duration(i) * time.Minute)
		if _, err := store.Create(context.Background(), userID, "user", string(rune('a'+i)), &ts); err != nil {
			t.Fatalf("create chat err=%v", err)
		}
	}

	got, err := store.ListByUser(context.Background(), userID, 3)
	if err != nil {
		t.Fatalf("list chat err=%v", err)
	}
	if len(got) != 3 {
		t.Fatalf("len = %d, want 3", len(got))
	}
	for i, want := range []string{"c", "d", "e"} {
		if got[i].Text != want {
			t.Fatalf("got[%d].Text = %q, want %q; all=%+v", i, got[i].Text, want, got)
		}
	}
	if !got[0].CreatedAt.Before(got[1].CreatedAt) || !got[1].CreatedAt.Before(got[2].CreatedAt) {
		t.Fatalf("messages not ascending: %+v", got)
	}
}

func newDataTestRouter(t *testing.T) (*gin.Engine, string) {
	t.Helper()
	refresh := auth.NewMemoryRefreshTokenStore()
	tokenRepo := auth.NewTokenRepo("0123456789abcdef0123456789abcdef", refresh)
	token, _, err := tokenRepo.NewAccessToken(123, time.Hour)
	if err != nil {
		t.Fatalf("new access token err=%v", err)
	}

	h := NewHandler(NewMemoryTaskStore(), NewMemoryChatStore(), tokenRepo)
	r := gin.New()
	v1 := r.Group("/v1")
	tasks := v1.Group("/tasks")
	tasks.POST("", h.CreateTask)
	tasks.PATCH("/:id", h.UpdateTask)
	return r, token
}
