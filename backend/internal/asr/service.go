package asr

import (
	"context"
	"errors"
	"fmt"
	"strings"
)

type Service interface {
	Transcribe(ctx context.Context, req TranscribeRequest) (TranscribeResult, error)
}

type TranscribeRequest struct {
	UserID     uint64
	Audio      []byte
	EngineType string
	Format     string
}

type TranscribeResult struct {
	Text      string `json:"text"`
	RequestID string `json:"requestId,omitempty"`
}

func NormalizeEngineType(raw string) string {
	s := strings.TrimSpace(strings.ToLower(raw))
	if s == "" {
		return "16k_zh"
	}
	return s
}

func NormalizeFormat(raw string) (string, error) {
	s := strings.TrimSpace(strings.ToLower(raw))
	if s == "" {
		return "wav", nil
	}
	switch s {
	case "wav", "pcm", "mp3", "opus", "speex", "silk", "sp":
		return s, nil
	default:
		return "", fmt.Errorf("unsupported audio format: %s", s)
	}
}

func ValidateRequest(req TranscribeRequest) error {
	if len(req.Audio) == 0 {
		return errors.New("empty audio")
	}
	return nil
}
