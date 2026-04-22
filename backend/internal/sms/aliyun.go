package sms

import (
	"context"
	"errors"
	"strings"

	"chatflow-backend/internal/config"

	"github.com/aliyun/alibaba-cloud-sdk-go/services/dysmsapi"
)

// Aliyun SMS (Dysmsapi)
//
// 说明：
// - 当前仅支持中国大陆手机号（由上层 auth.normalizePhoneCN 保证 11 位 1xxxxxxxxxx）
// - TemplateParam 按常见模板变量名使用 {"code": "<验证码>"}；如你的模板变量名不同，请调整模板或扩展配置
type AliyunSender struct {
	accessKeyID     string
	accessKeySecret string
	signName        string
	templateCode    string
	region          string
}

func NewAliyunSender(cfg config.Config) *AliyunSender {
	return &AliyunSender{
		accessKeyID:     cfg.AliyunAccessKeyID,
		accessKeySecret: cfg.AliyunAccessKeySecret,
		signName:        cfg.AliyunSmsSignName,
		templateCode:    cfg.AliyunSmsTemplateCode,
		region:          strings.TrimSpace(cfg.AliyunSmsRegion),
	}
}

func (s *AliyunSender) SendCode(ctx context.Context, phone string, code string) error {
	_ = ctx // SDK 本身不直接支持 context，这里保持接口一致

	region := strings.TrimSpace(s.region)
	if region == "" {
		region = "cn-hangzhou"
	}

	client, err := dysmsapi.NewClientWithAccessKey(region, s.accessKeyID, s.accessKeySecret)
	if err != nil {
		return err
	}

	req := dysmsapi.CreateSendSmsRequest()
	req.Scheme = "https"
	req.PhoneNumbers = strings.TrimSpace(phone)
	req.SignName = s.signName
	req.TemplateCode = s.templateCode
	// 常见短信模板变量：${code}
	req.TemplateParam = `{"code":"` + escapeJSONString(code) + `"}`

	resp, err := client.SendSms(req)
	if err != nil {
		return err
	}

	// resp.Code == "OK" 表示成功
	if strings.TrimSpace(resp.Code) != "OK" {
		msg := strings.TrimSpace(resp.Message)
		if msg == "" {
			msg = "send failed"
		}
		// 不把 phone/code 带回错误（避免泄露）
		return errors.New("aliyun sms send failed: " + resp.Code + ": " + msg)
	}

	return nil
}

func escapeJSONString(s string) string {
	// 验证码只应该是数字；这里做最小 escape，避免破坏 JSON
	// 不引入额外依赖，保持简单可控
	s = strings.ReplaceAll(s, `\`, `\\`)
	s = strings.ReplaceAll(s, `"`, `\"`)
	return s
}
