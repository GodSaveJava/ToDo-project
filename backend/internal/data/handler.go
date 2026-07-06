package data

import (
	"database/sql"
	"net/http"
	"strconv"
	"strings"
	"time"
	"unicode/utf8"

	"chatflow-backend/internal/auth"

	"github.com/gin-gonic/gin"
)

const maxTaskTitleRunes = 255

type Handler struct {
	tasks     TaskStore
	chats     ChatStore
	tokenRepo *auth.TokenRepo
}

func NewHandler(tasks TaskStore, chats ChatStore, tokenRepo *auth.TokenRepo) *Handler {
	return &Handler{tasks: tasks, chats: chats, tokenRepo: tokenRepo}
}

type createTaskReq struct {
	Title string `json:"title"`
}

type updateTaskReq struct {
	Title  *string `json:"title"`
	IsDone *bool   `json:"isDone"`
}

type createMessageReq struct {
	Role      string `json:"role"`
	Text      string `json:"text"`
	CreatedAt string `json:"createdAt,omitempty"`
}

func (h *Handler) ListTasks(c *gin.Context) {
	userID, ok := h.authUser(c)
	if !ok {
		return
	}
	items, err := h.tasks.ListByUser(c.Request.Context(), userID)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "load tasks failed"})
		return
	}
	c.JSON(http.StatusOK, gin.H{"tasks": items})
}

func (h *Handler) CreateTask(c *gin.Context) {
	userID, ok := h.authUser(c)
	if !ok {
		return
	}
	var req createTaskReq
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid request"})
		return
	}
	title := strings.TrimSpace(req.Title)
	if title == "" {
		c.JSON(http.StatusBadRequest, gin.H{"error": "title is required"})
		return
	}
	if utf8.RuneCountInString(title) > maxTaskTitleRunes {
		c.JSON(http.StatusBadRequest, gin.H{"error": "title is too long"})
		return
	}
	item, err := h.tasks.Create(c.Request.Context(), userID, title)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "create task failed"})
		return
	}
	c.JSON(http.StatusOK, gin.H{"task": item})
}

func (h *Handler) UpdateTask(c *gin.Context) {
	userID, ok := h.authUser(c)
	if !ok {
		return
	}
	id, err := strconv.ParseUint(c.Param("id"), 10, 64)
	if err != nil || id == 0 {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid task id"})
		return
	}
	var req updateTaskReq
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid request"})
		return
	}
	if req.Title == nil && req.IsDone == nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "nothing to update"})
		return
	}
	if req.Title != nil {
		trimmed := strings.TrimSpace(*req.Title)
		if trimmed == "" {
			c.JSON(http.StatusBadRequest, gin.H{"error": "title is required"})
			return
		}
		if utf8.RuneCountInString(trimmed) > maxTaskTitleRunes {
			c.JSON(http.StatusBadRequest, gin.H{"error": "title is too long"})
			return
		}
		req.Title = &trimmed
	}
	item, err := h.tasks.Update(c.Request.Context(), userID, id, req.Title, req.IsDone)
	if err == sql.ErrNoRows {
		c.JSON(http.StatusNotFound, gin.H{"error": "task not found"})
		return
	}
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "update task failed"})
		return
	}
	c.JSON(http.StatusOK, gin.H{"task": item})
}

func (h *Handler) DeleteTask(c *gin.Context) {
	userID, ok := h.authUser(c)
	if !ok {
		return
	}
	id, err := strconv.ParseUint(c.Param("id"), 10, 64)
	if err != nil || id == 0 {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid task id"})
		return
	}
	err = h.tasks.Delete(c.Request.Context(), userID, id)
	if err == sql.ErrNoRows {
		c.JSON(http.StatusNotFound, gin.H{"error": "task not found"})
		return
	}
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "delete task failed"})
		return
	}
	c.JSON(http.StatusOK, gin.H{"success": true})
}

func (h *Handler) ListChatMessages(c *gin.Context) {
	userID, ok := h.authUser(c)
	if !ok {
		return
	}
	limit, _ := strconv.Atoi(strings.TrimSpace(c.Query("limit")))
	items, err := h.chats.ListByUser(c.Request.Context(), userID, limit)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "load chat failed"})
		return
	}
	c.JSON(http.StatusOK, gin.H{"messages": items})
}

func (h *Handler) CreateChatMessage(c *gin.Context) {
	userID, ok := h.authUser(c)
	if !ok {
		return
	}
	var req createMessageReq
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid request"})
		return
	}
	role := strings.TrimSpace(strings.ToLower(req.Role))
	if role != "user" && role != "assistant" && role != "system" {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid role"})
		return
	}
	text := strings.TrimSpace(req.Text)
	if text == "" {
		c.JSON(http.StatusBadRequest, gin.H{"error": "text is required"})
		return
	}
	var createdAt *time.Time
	if strings.TrimSpace(req.CreatedAt) != "" {
		t, err := time.Parse(time.RFC3339, req.CreatedAt)
		if err != nil {
			c.JSON(http.StatusBadRequest, gin.H{"error": "invalid createdAt"})
			return
		}
		u := t.UTC()
		createdAt = &u
	}
	msg, err := h.chats.Create(c.Request.Context(), userID, role, text, createdAt)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "create chat message failed"})
		return
	}
	c.JSON(http.StatusOK, gin.H{"message": msg})
}

func (h *Handler) ClearChatMessages(c *gin.Context) {
	userID, ok := h.authUser(c)
	if !ok {
		return
	}
	if err := h.chats.ClearByUser(c.Request.Context(), userID); err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "clear chat failed"})
		return
	}
	c.JSON(http.StatusOK, gin.H{"success": true})
}

func (h *Handler) authUser(c *gin.Context) (uint64, bool) {
	access, parsed := auth.ParseBearerToken(c.GetHeader("Authorization"))
	if !parsed {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "missing access token"})
		return 0, false
	}
	userID, ok, err := h.tokenRepo.ParseAccessToken(access)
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
