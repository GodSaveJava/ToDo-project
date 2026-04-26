package llm

import (
	"net/http"
	"strings"

	"chatflow-backend/internal/auth"

	"github.com/gin-gonic/gin"
)

type Handler struct {
	svc       *Service
	tokenRepo *auth.TokenRepo
}

func NewHandler(svc *Service, tokenRepo *auth.TokenRepo) *Handler {
	return &Handler{svc: svc, tokenRepo: tokenRepo}
}

// ChatCompletions implements an OpenAI-compatible Chat Completions endpoint:
// POST /v1/chat/completions
//
// This endpoint is protected by our own access token (not a provider API key).
func (h *Handler) ChatCompletions(c *gin.Context) {
	access := strings.TrimSpace(strings.TrimPrefix(c.GetHeader("Authorization"), "Bearer"))
	if access == "" {
		access = strings.TrimSpace(strings.TrimPrefix(c.GetHeader("Authorization"), "Bearer "))
	}
	userID, ok, err := h.tokenRepo.ParseAccessToken(strings.TrimSpace(access))
	if err != nil {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "invalid access token"})
		return
	}
	if !ok || userID == 0 {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "missing access token"})
		return
	}

	var req ChatRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "请求格式不正确"})
		return
	}

	resp, err := h.svc.Chat(c.Request.Context(), req)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}

	// Minimal OpenAI-compatible response.
	c.JSON(http.StatusOK, gin.H{
		"choices": []gin.H{
			{
				"message": gin.H{
					"role":    "assistant",
					"content": resp.Reply,
				},
			},
		},
		"reply": resp.Reply, // convenient for non-OpenAI clients
	})
}

