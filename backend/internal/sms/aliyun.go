package sms

import (
	"context"
	"errors"
	"strings"

	"chatflow-backend/internal/config"

	openapi "github.com/alibabacloud-go/darabonba-openapi/v2/client"
	dypns "github.com/alibabacloud-go/dypnsapi-20170525/v2/client"
	util "github.com/alibabacloud-go/tea-utils/v2/service"
	"github.com/alibabacloud-go/tea/tea"
)

// AliyunSmsVerifySender uses Alibaba Cloud PNVS (Dypnsapi) to send and verify SMS codes.
//
// APIs:
// - SendSmsVerifyCode
// - CheckSmsVerifyCode
//
// The verification code is generated and validated by Aliyun (provider-side),
// and the backend never stores nor logs the code.
type AliyunSmsVerifySender struct {
	client          *dypns.Client
	signName        string
	templateCode    string
	schemeName      string
	validTimeSec    int64
	intervalSec     int64
	duplicatePolicy int64
}

func NewAliyunSmsVerifySender(cfg config.Config) (*AliyunSmsVerifySender, error) {
	endpoint := "dypnsapi.aliyuncs.com"
	region := strings.TrimSpace(cfg.AliyunSmsRegion)
	if region == "" {
		region = "cn-hangzhou"
	}

	ocfg := &openapi.Config{
		AccessKeyId:     tea.String(cfg.AliyunAccessKeyID),
		AccessKeySecret: tea.String(cfg.AliyunAccessKeySecret),
		Endpoint:        tea.String(endpoint),
		RegionId:        tea.String(region),
	}
	c, err := dypns.NewClient(ocfg)
	if err != nil {
		return nil, err
	}

	vt := int64(cfg.SmsCodeTTLSeconds)
	if vt <= 0 {
		vt = 300
	}
	iv := int64(cfg.SmsCooldownSeconds)
	if iv <= 0 {
		iv = 60
	}

	return &AliyunSmsVerifySender{
		client:          c,
		signName:        cfg.AliyunSmsSignName,
		templateCode:    cfg.AliyunSmsTemplateCode,
		schemeName:      strings.TrimSpace(cfg.AliyunPnvsSchemeName), // optional; use default scheme when empty
		validTimeSec:    vt,
		intervalSec:     iv,
		duplicatePolicy: 1, // latest overwrites old by default
	}, nil
}

func (s *AliyunSmsVerifySender) SendVerifyCode(ctx context.Context, phone string) (string, error) {
	_ = ctx // SDK doesn't support context directly; use runtime timeouts instead.

	p := strings.TrimSpace(phone)
	if p == "" {
		return "", errors.New("empty phone")
	}

	req := &dypns.SendSmsVerifyCodeRequest{
		PhoneNumber:  tea.String(p),
		CountryCode:  tea.String("86"),
		SignName:     tea.String(s.signName),
		TemplateCode: tea.String(s.templateCode),
		// IMPORTANT: The service generates the code; TemplateParam uses a placeholder.
		// Docs recommend: {"code":"##code##","min":"5"} (API-generated and can be checked by Aliyun).
		TemplateParam:    tea.String(`{"code":"##code##","min":"5"}`),
		ValidTime:        tea.Int64(s.validTimeSec),
		Interval:         tea.Int64(s.intervalSec),
		DuplicatePolicy:  tea.Int64(s.duplicatePolicy),
		ReturnVerifyCode: tea.Bool(false),
	}
	if strings.TrimSpace(s.schemeName) != "" {
		req.SchemeName = tea.String(strings.TrimSpace(s.schemeName))
	}

	runtime := &util.RuntimeOptions{}
	runtime.SetConnectTimeout(5 * 1000)
	runtime.SetReadTimeout(10 * 1000)
	resp, err := s.client.SendSmsVerifyCodeWithOptions(req, runtime)
	if err != nil {
		return "", err
	}
	if resp == nil || resp.Body == nil {
		return "", errors.New("aliyun sms verify: empty response")
	}
	code := tea.StringValue(resp.Body.Code)
	if code != "OK" {
		msg := strings.TrimSpace(tea.StringValue(resp.Body.Message))
		if msg == "" {
			msg = "send failed"
		}
		return "", errors.New("aliyun sms verify send failed: " + code + ": " + msg)
	}
	if resp.Body.Success != nil && !tea.BoolValue(resp.Body.Success) {
		return "", errors.New("aliyun sms verify send failed")
	}

	// Token is optional for later verification (CheckSmsVerifyCode does not require it),
	// but we return BizId for correlation/debug (non-sensitive).
	token := ""
	if resp.Body.Model != nil && resp.Body.Model.BizId != nil {
		token = strings.TrimSpace(tea.StringValue(resp.Body.Model.BizId))
	}
	return token, nil
}

func (s *AliyunSmsVerifySender) CheckVerifyCode(ctx context.Context, phone string, code string, token string) (bool, error) {
	_ = ctx   // SDK doesn't support context directly; use runtime timeouts instead.
	_ = token // not required by CheckSmsVerifyCode API

	p := strings.TrimSpace(phone)
	c := strings.TrimSpace(code)
	if p == "" || c == "" {
		return false, nil
	}

	req := &dypns.CheckSmsVerifyCodeRequest{
		PhoneNumber: tea.String(p),
		CountryCode: tea.String("86"),
		VerifyCode:  tea.String(c),
	}
	if strings.TrimSpace(s.schemeName) != "" {
		req.SchemeName = tea.String(strings.TrimSpace(s.schemeName))
	}

	runtime := &util.RuntimeOptions{}
	runtime.SetConnectTimeout(5 * 1000)
	runtime.SetReadTimeout(10 * 1000)

	r, err := s.client.CheckSmsVerifyCodeWithOptions(req, runtime)
	if err != nil {
		return false, err
	}
	if r == nil || r.Body == nil {
		return false, errors.New("aliyun sms verify: empty response")
	}
	if tea.StringValue(r.Body.Code) != "OK" {
		msg := strings.TrimSpace(tea.StringValue(r.Body.Message))
		if msg == "" {
			msg = "check failed"
		}
		return false, errors.New("aliyun sms verify check failed: " + tea.StringValue(r.Body.Code) + ": " + msg)
	}
	// If verification fails, the API may still return OK with VerifyResult != PASS.
	verifyResult := ""
	if r.Body.Model != nil && r.Body.Model.VerifyResult != nil {
		verifyResult = strings.TrimSpace(tea.StringValue(r.Body.Model.VerifyResult))
	}
	return strings.EqualFold(verifyResult, "PASS"), nil
}

var _ Verifier = (*AliyunSmsVerifySender)(nil)
