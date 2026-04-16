package sms

import (
	"context"
	"log"
)

type Sender interface {
	SendCode(ctx context.Context, phone string, code string) error
}

type MockSender struct{}

func NewMockSender() *MockSender {
	return &MockSender{}
}

func (s *MockSender) SendCode(ctx context.Context, phone string, code string) error {
	log.Printf("[SMS MOCK] phone=%s code=%s", phone, code)
	return nil
}

