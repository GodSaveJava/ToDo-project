package coaching

import (
	"net/http"
	"strings"
	"time"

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

type saveProfileReq struct {
	Tone              string `json:"tone"`
	CoachingIntensity string `json:"coachingIntensity"`
	NudgeFrequency    int    `json:"nudgeFrequency"`
}

type historyMessage struct {
	Role    string `json:"role"`
	Content string `json:"content"`
}

type analyzeReq struct {
	Input      string           `json:"input"`
	PlanLocked bool             `json:"planLocked"`
	History    []historyMessage `json:"history,omitempty"`
}

func (h *Handler) GetProfile(c *gin.Context) {
	userID, ok := h.authUser(c)
	if !ok {
		return
	}
	profile, err := h.svc.LoadProfile(c.Request.Context(), userID)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "load profile failed"})
		return
	}
	c.JSON(http.StatusOK, gin.H{"profile": profile})
}

func (h *Handler) SaveProfile(c *gin.Context) {
	userID, ok := h.authUser(c)
	if !ok {
		return
	}
	var req saveProfileReq
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid request"})
		return
	}
	saved, err := h.svc.SaveProfile(c.Request.Context(), userID, Profile{
		Tone:              strings.TrimSpace(req.Tone),
		CoachingIntensity: Intensity(strings.TrimSpace(req.CoachingIntensity)),
		NudgeFrequency:    req.NudgeFrequency,
	})
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "save profile failed"})
		return
	}
	c.JSON(http.StatusOK, gin.H{"profile": saved})
}

func (h *Handler) Analyze(c *gin.Context) {
	userID, ok := h.authUser(c)
	if !ok {
		return
	}
	var req analyzeReq
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid request"})
		return
	}
	profile, _ := h.svc.LoadProfile(c.Request.Context(), userID)
	history := make([]HistoryMessage, 0, len(req.History))
	for _, m := range req.History {
		role := strings.TrimSpace(m.Role)
		content := strings.TrimSpace(m.Content)
		if (role == "user" || role == "assistant") && content != "" {
			history = append(history, HistoryMessage{Role: role, Content: content})
		}
	}
	if len(history) > 4 {
		history = history[len(history)-4:]
	}

	result, err := h.svc.Analyze(
		c.Request.Context(),
		userID,
		req.Input,
		profile,
		AnalyzeContext{PlanLocked: req.PlanLocked, History: history},
	)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "analyze failed"})
		return
	}
	c.JSON(http.StatusOK, gin.H{"result": result})
}

func (h *Handler) DoneSummary(c *gin.Context) {
	userID, ok := h.authUser(c)
	if !ok {
		return
	}
	target := time.Now().UTC()
	if day := strings.TrimSpace(c.Query("date")); day != "" {
		parsed, err := time.Parse("2006-01-02", day)
		if err != nil {
			c.JSON(http.StatusBadRequest, gin.H{"error": "invalid date"})
			return
		}
		target = parsed.UTC()
	}
	summary, err := h.svc.DoneSummary(c.Request.Context(), userID, target)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "build summary failed"})
		return
	}
	c.JSON(http.StatusOK, gin.H{"summary": summary})
}

func (h *Handler) authUser(c *gin.Context) (uint64, bool) {
	access := strings.TrimSpace(strings.TrimPrefix(c.GetHeader("Authorization"), "Bearer"))
	if access == "" {
		access = strings.TrimSpace(strings.TrimPrefix(c.GetHeader("Authorization"), "Bearer "))
	}
	userID, ok, err := h.tokenRepo.ParseAccessToken(strings.TrimSpace(access))
	if err != nil {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "invalid access token"})
		return 0, false
	}
	if !ok || userID == 0 {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "missing access token"})
		return 0, false
	}
	return userID, true
}
