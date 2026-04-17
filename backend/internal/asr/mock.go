package asr

import (
	"context"
	"time"
)

type MockService struct{}

func NewMockService() *MockService { return &MockService{} }

func (s *MockService) Transcribe(ctx context.Context, req TranscribeRequest) (TranscribeResult, error) {
	_ = ctx
	_ = req
	return TranscribeResult{
		Text:      "（mock）我刚刚说的是：把这个功能先做成最小可用版",
		RequestID: time.Now().UTC().Format("20060102T150405Z"),
	}, nil
}
