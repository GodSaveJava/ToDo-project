package asr

import (
	"context"
	"crypto/hmac"
	"crypto/sha1"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"math/rand"
	"net/url"
	"sort"
	"strconv"
	"strings"
	"sync"
	"sync/atomic"
	"time"

	"chatflow-backend/internal/config"

	"github.com/gorilla/websocket"
)

type tencentRealtimeConfig struct {
	EngineModelType string
	VoiceID         string
	NeedVad         int
	FilterPunc      int
}

type tencentRealtimeConn struct {
	cfg config.Config
	ws  *websocket.Conn

	mu sync.Mutex // serialize writes
}

type tencentRealtimeResult struct {
	SliceType    int    `json:"slice_type"`
	Index        int    `json:"index"`
	StartTime    int    `json:"start_time"`
	EndTime      int    `json:"end_time"`
	VoiceTextStr string `json:"voice_text_str"`
}

type tencentRealtimeMsg struct {
	Code      int                    `json:"code"`
	Message   string                 `json:"message"`
	VoiceID   string                 `json:"voice_id"`
	MessageID string                 `json:"message_id"`
	Result    *tencentRealtimeResult `json:"result,omitempty"`
	Final     int                    `json:"final"`
}

func newTencentRealtimeConn(ctx context.Context, cfg config.Config, rc tencentRealtimeConfig) (*tencentRealtimeConn, error) {
	wsURL, err := buildTencentRealtimeURL(cfg, rc)
	if err != nil {
		return nil, err
	}

	d := websocket.Dialer{
		HandshakeTimeout: 6 * time.Second,
	}
	ws, _, err := d.DialContext(ctx, wsURL, nil)
	if err != nil {
		return nil, err
	}

	c := &tencentRealtimeConn{cfg: cfg, ws: ws}

	// Handshake response (text JSON)
	_ = ws.SetReadDeadline(time.Now().Add(6 * time.Second))
	mt, b, err := ws.ReadMessage()
	if err != nil {
		ws.Close()
		return nil, err
	}
	if mt != websocket.TextMessage {
		ws.Close()
		return nil, errors.New("upstream handshake: expected text message")
	}
	var msg tencentRealtimeMsg
	if err := json.Unmarshal(b, &msg); err != nil {
		ws.Close()
		return nil, err
	}
	if msg.Code != 0 {
		ws.Close()
		return nil, fmt.Errorf("upstream handshake failed code=%d message=%s", msg.Code, msg.Message)
	}
	_ = ws.SetReadDeadline(time.Time{})

	return c, nil
}

func (c *tencentRealtimeConn) Close() {
	c.mu.Lock()
	defer c.mu.Unlock()
	_ = c.ws.WriteControl(websocket.CloseMessage, websocket.FormatCloseMessage(websocket.CloseNormalClosure, "bye"), time.Now().Add(1*time.Second))
	_ = c.ws.Close()
}

func (c *tencentRealtimeConn) ReadResult() (tencentRealtimeMsg, bool, error) {
	mt, b, err := c.ws.ReadMessage()
	if err != nil {
		// normal close
		return tencentRealtimeMsg{}, false, err
	}
	if mt != websocket.TextMessage {
		return tencentRealtimeMsg{}, true, nil
	}
	var msg tencentRealtimeMsg
	if err := json.Unmarshal(b, &msg); err != nil {
		return tencentRealtimeMsg{}, true, nil
	}
	return msg, true, nil
}

func (c *tencentRealtimeConn) SendLoop(
	ctx context.Context,
	frames <-chan []byte,
	endSignal <-chan struct{},
	_ *atomic.Bool,
) error {
	// 16k PCM: 1280 bytes per 40ms
	const (
		frameBytes = 1280
		tickDur    = 40 * time.Millisecond
		maxTotal   = 12 * 1024 * 1024 // hard cap
	)

	var (
		buf       []byte
		totalSent int
	)

	ticker := time.NewTicker(tickDur)
	defer ticker.Stop()

	flushAndClose := func() error {
		// send remaining data (paced) until buffer empty
		for len(buf) > 0 {
			select {
			case <-ctx.Done():
				return ctx.Err()
			case <-ticker.C:
				n := frameBytes
				if len(buf) < n {
					n = len(buf)
				}
				if err := c.writeBinary(buf[:n]); err != nil {
					return err
				}
				totalSent += n
				buf = buf[n:]
			}
		}
		c.mu.Lock()
		defer c.mu.Unlock()
		_ = c.ws.WriteControl(websocket.CloseMessage, websocket.FormatCloseMessage(websocket.CloseNormalClosure, "end"), time.Now().Add(1*time.Second))
		return nil
	}

	for {
		select {
		case <-ctx.Done():
			return ctx.Err()
		case <-endSignal:
			return flushAndClose()
		case b, ok := <-frames:
			if !ok {
				return flushAndClose()
			}
			if len(b) == 0 {
				continue
			}
			// Bound total to prevent unbounded memory / bill shock
			if totalSent+len(buf)+len(b) > maxTotal {
				return errors.New("audio too large")
			}
			buf = append(buf, b...)
		case <-ticker.C:
			if len(buf) < frameBytes {
				continue
			}
			chunk := buf[:frameBytes]
			if err := c.writeBinary(chunk); err != nil {
				return err
			}
			totalSent += len(chunk)
			buf = buf[frameBytes:]
		}
	}
}

func (c *tencentRealtimeConn) writeBinary(b []byte) error {
	c.mu.Lock()
	defer c.mu.Unlock()
	_ = c.ws.SetWriteDeadline(time.Now().Add(3 * time.Second))
	return c.ws.WriteMessage(websocket.BinaryMessage, b)
}

// buildTencentRealtimeURL follows Tencent Real-Time Speech Recognition (WebSocket) v2 signature rules.
// Docs: https://www.tencentcloud.com/document/product/1118/53937
func buildTencentRealtimeURL(cfg config.Config, rc tencentRealtimeConfig) (string, error) {
	host := "asr.cloud.tencent.com"
	path := "/asr/v2/" + strings.TrimSpace(cfg.TencentAsrAppID)
	if strings.TrimSpace(cfg.TencentAsrAppID) == "" {
		return "", errors.New("missing TENCENT_ASR_APP_ID")
	}

	now := time.Now().Unix()
	exp := now + 60 // short-lived signature
	nonce := rand.New(rand.NewSource(time.Now().UnixNano())).Intn(999999999) + 1

	engine := strings.TrimSpace(rc.EngineModelType)
	if engine == "" {
		engine = "16k_zh"
	}
	voiceID := strings.TrimSpace(rc.VoiceID)
	if voiceID == "" {
		return "", errors.New("missing voiceId")
	}

	params := map[string]string{
		"secretid":          cfg.TencentSecretID,
		"timestamp":         strconv.FormatInt(now, 10),
		"expired":           strconv.FormatInt(exp, 10),
		"nonce":             strconv.Itoa(nonce),
		"engine_model_type": engine,
		"voice_id":          voiceID,
		"voice_format":      "1", // pcm
		"needvad":           strconv.Itoa(rc.NeedVad),
		"filter_punc":       strconv.Itoa(rc.FilterPunc),
	}
	if strings.TrimSpace(cfg.TencentSecretID) == "" || strings.TrimSpace(cfg.TencentSecretKey) == "" {
		return "", errors.New("missing tencent secret")
	}

	plain := signaturePlaintext(host, path, params)
	sig := hmacSha1Base64(plain, cfg.TencentSecretKey)

	uv := url.Values{}
	for k, v := range params {
		uv.Set(k, v)
	}
	uv.Set("signature", sig)

	return "wss://" + host + path + "?" + uv.Encode(), nil
}

func signaturePlaintext(host, path string, params map[string]string) string {
	keys := make([]string, 0, len(params))
	for k := range params {
		if k == "signature" {
			continue
		}
		keys = append(keys, k)
	}
	sort.Strings(keys)
	var b strings.Builder
	b.WriteString(host)
	b.WriteString(path)
	b.WriteString("?")
	for i, k := range keys {
		if i > 0 {
			b.WriteString("&")
		}
		b.WriteString(k)
		b.WriteString("=")
		b.WriteString(params[k])
	}
	return b.String()
}

func hmacSha1Base64(plain, secret string) string {
	mac := hmac.New(sha1.New, []byte(secret))
	_, _ = mac.Write([]byte(plain))
	return base64.StdEncoding.EncodeToString(mac.Sum(nil))
}
