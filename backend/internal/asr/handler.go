package asr

import (
	"io"
	"log"
	"net/http"
	"path/filepath"
	"strings"
	"time"

	"chatflow-backend/internal/auth"

	"github.com/gin-gonic/gin"
)

type Handler struct {
	svc       Service
	tokenRepo *auth.TokenRepo
}

func NewHandler(svc Service, tokenRepo *auth.TokenRepo) *Handler {
	return &Handler{svc: svc, tokenRepo: tokenRepo}
}

func (h *Handler) Transcribe(c *gin.Context) {
	startAt := time.Now()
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

	file, err := c.FormFile("file")
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "missing file"})
		return
	}
	f, err := file.Open()
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "open file failed"})
		return
	}
	defer f.Close()

	// 10MB 上限（足够覆盖几十秒 WAV/OPUS）
	const maxBytes = 10 * 1024 * 1024
	data, err := io.ReadAll(io.LimitReader(f, maxBytes+1))
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "read file failed"})
		return
	}
	if len(data) > maxBytes {
		c.JSON(http.StatusBadRequest, gin.H{"error": "file too large"})
		return
	}

	engineRaw := strings.TrimSpace(c.PostForm("engineType"))
	formatRaw := strings.TrimSpace(c.PostForm("format"))
	engine := engineRaw
	format := formatRaw
	if format == "" {
		ext := strings.ToLower(strings.TrimPrefix(filepath.Ext(file.Filename), "."))
		format = ext
	}

	format, err = NormalizeFormat(format)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}

	req := TranscribeRequest{
		UserID:     userID,
		Audio:      data,
		EngineType: engine,
		Format:     format,
	}

	res, err := h.svc.Transcribe(c.Request.Context(), req)
	if err != nil {
		log.Printf("asr transcribe failed user=%d engine=%s format=%s bytes=%d dur=%s err=%v",
			userID, req.EngineType, req.Format, len(req.Audio), time.Since(startAt), err)
		c.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}

	if strings.TrimSpace(res.Text) == "" {
		log.Printf("asr transcribe empty user=%d engine=%s format=%s bytes=%d dur=%s requestId=%s",
			userID, req.EngineType, req.Format, len(req.Audio), time.Since(startAt), res.RequestID)
	} else {
		log.Printf("asr transcribe ok user=%d engine=%s format=%s bytes=%d dur=%s requestId=%s textLen=%d",
			userID, req.EngineType, req.Format, len(req.Audio), time.Since(startAt), res.RequestID, len(res.Text))
	}
	log.Printf("asr request meta user=%d filename=%s engineRaw=%q formatRaw=%q",
		userID, file.Filename, engineRaw, formatRaw)
	c.JSON(http.StatusOK, res)
}
