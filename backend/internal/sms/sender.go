package sms

import (
	"context"
	"crypto/rand"
	"log"
	"math/big"
	"os"
	"strings"
)

// Verifier sends and verifies SMS verification codes.
//
// The `token` is an opaque value returned by SendVerifyCode and later passed to CheckVerifyCode.
// - Aliyun PNVS: token may be BizId (optional; CheckSmsVerifyCode does not require it).
// - Mock: token is the generated verification code.
type Verifier interface {
	SendVerifyCode(ctx context.Context, phone string) (token string, err error)
	CheckVerifyCode(ctx context.Context, phone string, code string, token string) (ok bool, err error)
}

type MockSender struct{}

func NewMockSender() *MockSender {
	return &MockSender{}
}

func (s *MockSender) SendVerifyCode(ctx context.Context, phone string) (string, error) {
	_ = ctx
	code := randomDigits(6)

	// 安全默认：不输出验证码，避免日志泄露。
	// 如需本地调试查看验证码：设置 SMS_MOCK_ECHO_CODE=1（仅限本机开发环境）。
	if strings.TrimSpace(os.Getenv("SMS_MOCK_ECHO_CODE")) == "1" {
		log.Printf("[SMS MOCK] phoneLast4=%s code=%s", last4(phone), code)
	} else {
		log.Printf("[SMS MOCK] phoneLast4=%s", last4(phone))
	}
	return code, nil
}

func (s *MockSender) CheckVerifyCode(ctx context.Context, phone string, code string, token string) (bool, error) {
	_ = ctx
	_ = phone
	c := strings.TrimSpace(code)
	t := strings.TrimSpace(token)
	if c == "" || t == "" {
		return false, nil
	}
	return c == t, nil
}

func last4(phone string) string {
	p := strings.TrimSpace(phone)
	if len(p) <= 4 {
		return p
	}
	return p[len(p)-4:]
}

func randomDigits(n int) string {
	if n <= 0 {
		return ""
	}
	max := big.NewInt(1)
	for i := 0; i < n; i++ {
		max.Mul(max, big.NewInt(10))
	}
	x, err := rand.Int(rand.Reader, max)
	if err != nil {
		return strings.Repeat("0", n)
	}
	s := x.Text(10)
	for len(s) < n {
		s = "0" + s
	}
	return s
}

var _ Verifier = (*MockSender)(nil)
