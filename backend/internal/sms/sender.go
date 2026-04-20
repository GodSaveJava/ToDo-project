package sms

import (
	"context"
	"log"
	"os"
	"strings"
)

type Sender interface {
	SendCode(ctx context.Context, phone string, code string) error
}

type MockSender struct{}

func NewMockSender() *MockSender {
	return &MockSender{}
}

func (s *MockSender) SendCode(ctx context.Context, phone string, code string) error {
	_ = ctx
	// 安全默认：不输出完整手机号/验证码，避免日志泄露。
	// 如需本地调试查看验证码：设置 SMS_MOCK_ECHO_CODE=1（仅限本机开发环境）。
	if strings.TrimSpace(os.Getenv("SMS_MOCK_ECHO_CODE")) == "1" {
		log.Printf("[SMS MOCK] phoneLast4=%s code=%s", last4(phone), code)
		return nil
	}
	log.Printf("[SMS MOCK] phoneLast4=%s", last4(phone))
	return nil
}

func last4(phone string) string {
	p := strings.TrimSpace(phone)
	if len(p) <= 4 {
		return p
	}
	return p[len(p)-4:]
}
