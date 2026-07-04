package sms

import (
	"context"
	"testing"
)

func TestAliyunSmsVerifySender_CheckVerifyCodeUsesLocalTokenWhenPresent(t *testing.T) {
	s := &AliyunSmsVerifySender{}

	ok, err := s.CheckVerifyCode(context.Background(), "13622672470", "123456", "123456")
	if err != nil {
		t.Fatalf("expected nil err, got %v", err)
	}
	if !ok {
		t.Fatalf("expected ok=true when code matches token")
	}

	ok, err = s.CheckVerifyCode(context.Background(), "13622672470", "123456", "654321")
	if err != nil {
		t.Fatalf("expected nil err, got %v", err)
	}
	if ok {
		t.Fatalf("expected ok=false when code does not match token")
	}
}
