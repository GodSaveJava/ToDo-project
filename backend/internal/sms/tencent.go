package sms

import (
	"bytes"
	"context"
	"crypto/hmac"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"strings"
	"time"

	"chatflow-backend/internal/config"
)

// Tencent Cloud SMS API (TC3-HMAC-SHA256)
//
// 文档参考：
// - TC3 签名： https://cloud.tencent.com/document/product/1278/59784
// - SendSms：  https://cloud.tencent.com/document/product/382/55981
//
// 这里实现最小可用的签名与请求发送，避免引入 SDK 依赖。
type TencentSender struct {
	secretID     string
	secretKey    string
	sdkAppID     string
	signName     string
	templateID   string
	httpClient   *http.Client
	region       string
	endpointHost string
}

func NewTencentSender(cfg config.Config) *TencentSender {
	return &TencentSender{
		secretID:     cfg.TencentSecretID,
		secretKey:    cfg.TencentSecretKey,
		sdkAppID:     cfg.TencentSmsSdkAppID,
		signName:     cfg.TencentSmsSignName,
		templateID:   cfg.TencentSmsTemplateID,
		httpClient:   &http.Client{Timeout: 10 * time.Second},
		region:       "ap-guangzhou",
		endpointHost: "sms.tencentcloudapi.com",
	}
}

func (s *TencentSender) SendCode(ctx context.Context, phone string, code string) error {
	body := map[string]any{
		"PhoneNumberSet": []string{normalizeE164CN(phone)},
		"SmsSdkAppId":    s.sdkAppID,
		"SignName":       s.signName,
		"TemplateId":     s.templateID,
		"TemplateParamSet": []string{
			code,
		},
	}

	payload, _ := json.Marshal(body)

	now := time.Now().UTC()
	date := now.Format("2006-01-02")
	timestamp := fmt.Sprintf("%d", now.Unix())

	service := "sms"
	action := "SendSms"
	version := "2021-01-11"

	canonicalHeaders := "content-type:application/json\nhost:" + s.endpointHost + "\n"
	signedHeaders := "content-type;host"
	hashedPayload := sha256Hex(payload)

	canonicalRequest := strings.Join([]string{
		"POST",
		"/",
		"",
		canonicalHeaders,
		signedHeaders,
		hashedPayload,
	}, "\n")

	algorithm := "TC3-HMAC-SHA256"
	credentialScope := date + "/" + service + "/tc3_request"
	stringToSign := strings.Join([]string{
		algorithm,
		timestamp,
		credentialScope,
		sha256Hex([]byte(canonicalRequest)),
	}, "\n")

	secretDate := hmacSHA256([]byte("TC3"+s.secretKey), []byte(date))
	secretService := hmacSHA256(secretDate, []byte(service))
	secretSigning := hmacSHA256(secretService, []byte("tc3_request"))
	signature := hex.EncodeToString(hmacSHA256(secretSigning, []byte(stringToSign)))

	authorization := fmt.Sprintf(
		"%s Credential=%s/%s, SignedHeaders=%s, Signature=%s",
		algorithm,
		s.secretID,
		credentialScope,
		signedHeaders,
		signature,
	)

	req, _ := http.NewRequestWithContext(
		ctx,
		http.MethodPost,
		"https://"+s.endpointHost,
		bytes.NewReader(payload),
	)
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Host", s.endpointHost)
	req.Header.Set("X-TC-Action", action)
	req.Header.Set("X-TC-Version", version)
	req.Header.Set("X-TC-Region", s.region)
	req.Header.Set("X-TC-Timestamp", timestamp)
	req.Header.Set("Authorization", authorization)

	resp, err := s.httpClient.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()

	raw, _ := io.ReadAll(resp.Body)
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		return fmt.Errorf("tencent sms http %d: %s", resp.StatusCode, string(raw))
	}

	// 只做最小检查：如果 Response.Error 不为空则认为失败
	var envelope struct {
		Response struct {
			RequestID     string `json:"RequestId"`
			SendStatusSet []struct {
				PhoneNumber string `json:"PhoneNumber"`
				Code        string `json:"Code"`
				Message     string `json:"Message"`
			} `json:"SendStatusSet"`
			Error *struct {
				Code    string `json:"Code"`
				Message string `json:"Message"`
			} `json:"Error"`
		} `json:"Response"`
	}
	if err := json.Unmarshal(raw, &envelope); err != nil {
		return nil // 解析失败不阻塞（避免因为字段差异导致误判）
	}
	if envelope.Response.Error != nil && envelope.Response.Error.Code != "" {
		return fmt.Errorf("tencent sms error %s: %s", envelope.Response.Error.Code, envelope.Response.Error.Message)
	}
	// 进一步检查 SendStatusSet，避免“HTTP 200 但短信投递失败”被误判为成功。
	if len(envelope.Response.SendStatusSet) > 0 {
		st := envelope.Response.SendStatusSet[0]
		if st.Code != "" && st.Code != "Ok" {
			msg := strings.TrimSpace(st.Message)
			if msg == "" {
				msg = "send failed"
			}
			if len(msg) > 200 {
				msg = msg[:200]
			}
			return fmt.Errorf("tencent sms status %s: %s", st.Code, msg)
		}
	}

	return nil
}

func sha256Hex(b []byte) string {
	sum := sha256.Sum256(b)
	return hex.EncodeToString(sum[:])
}

func hmacSHA256(key []byte, msg []byte) []byte {
	mac := hmac.New(sha256.New, key)
	mac.Write(msg)
	return mac.Sum(nil)
}

func normalizeE164CN(phone string) string {
	p := strings.TrimSpace(phone)
	p = strings.TrimPrefix(p, "+")
	if strings.HasPrefix(p, "86") {
		p = strings.TrimPrefix(p, "86")
	}
	p = strings.TrimSpace(p)
	if !strings.HasPrefix(p, "1") {
		// 不强制校验，交给上层校验；这里只兜底加前缀
	}
	return "+86" + p
}
