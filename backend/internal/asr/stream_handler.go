package asr

import (
	"context"
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"log"
	"net/http"
	"strings"
	"sync"
	"sync/atomic"
	"time"

	"chatflow-backend/internal/auth"
	"chatflow-backend/internal/config"

	"github.com/gin-gonic/gin"
	"github.com/gorilla/websocket"
)

type StreamHandler struct {
	cfg       config.Config
	tokenRepo *auth.TokenRepo
}

func NewStreamHandler(cfg config.Config, tokenRepo *auth.TokenRepo) *StreamHandler {
	return &StreamHandler{cfg: cfg, tokenRepo: tokenRepo}
}

type streamStartMsg struct {
	Type       string `json:"type"`
	EngineType string `json:"engineType"`
	Format     string `json:"format"`
	VoiceID    string `json:"voiceId"`
	NeedVad    *int   `json:"needVad,omitempty"`
	FilterPunc *int   `json:"filterPunc,omitempty"`
}

type streamClientMsg struct {
	Type string `json:"type"`
}

type streamServerMsg struct {
	Type      string `json:"type"`
	Text      string `json:"text,omitempty"`
	SliceType int    `json:"sliceType,omitempty"`
	Final     int    `json:"final,omitempty"`
	VoiceID   string `json:"voiceId,omitempty"`
	RequestID string `json:"requestId,omitempty"`
	Code      int    `json:"code,omitempty"`
	Message   string `json:"message,omitempty"`
}

var (
	wsUpgrader = websocket.Upgrader{
		ReadBufferSize:  4096,
		WriteBufferSize: 4096,
		// MVP：允许 App/真机调试直接连；生产应限制 Origin
		CheckOrigin: func(r *http.Request) bool { return true },
	}
	activeStreams sync.Map // userID(uint64) -> *int32
)

func (h *StreamHandler) Stream(c *gin.Context) {
	userID, ok := h.mustUserID(c)
	if !ok {
		return
	}

	if !h.tryAcquireUserStream(userID) {
		c.JSON(http.StatusTooManyRequests, gin.H{"error": "too many concurrent streams"})
		return
	}
	defer h.releaseUserStream(userID)

	requestID, _ := randomVoiceID()

	conn, err := wsUpgrader.Upgrade(c.Writer, c.Request, nil)
	if err != nil {
		log.Printf("asr stream upgrade failed user=%d err=%v", userID, err)
		return
	}
	defer conn.Close()

	ctx, cancel := context.WithCancel(c.Request.Context())
	defer cancel()

	start, err := readStartMsg(conn)
	if err != nil {
		log.Printf("asr stream start msg invalid user=%d requestId=%s err=%v", userID, requestID, err)
		_ = writeJSON(conn, streamServerMsg{Type: "error", Code: 400, Message: "invalid start message", RequestID: requestID})
		return
	}

	engine := NormalizeEngineType(start.EngineType)
	format, err := NormalizeFormat(start.Format)
	if err != nil {
		log.Printf("asr stream start msg invalid user=%d requestId=%s err=%v", userID, requestID, err)
		_ = writeJSON(conn, streamServerMsg{Type: "error", Code: 400, Message: err.Error(), RequestID: requestID})
		return
	}
	if format != "pcm" {
		log.Printf("asr stream start msg invalid user=%d requestId=%s format=%s", userID, requestID, format)
		_ = writeJSON(conn, streamServerMsg{Type: "error", Code: 400, Message: "streaming only supports pcm", RequestID: requestID})
		return
	}

	voiceID := strings.TrimSpace(start.VoiceID)
	if voiceID == "" {
		voiceID, err = randomVoiceID()
		if err != nil {
			log.Printf("asr stream voiceId generate failed user=%d requestId=%s err=%v", userID, requestID, err)
			_ = writeJSON(conn, streamServerMsg{Type: "error", Code: 500, Message: "generate voiceId failed", RequestID: requestID})
			return
		}
	}
	if len(voiceID) != 16 {
		log.Printf("asr stream voiceId invalid user=%d requestId=%s voiceIdLen=%d", userID, requestID, len(voiceID))
		_ = writeJSON(conn, streamServerMsg{Type: "error", Code: 400, Message: "voiceId must be 16 chars", RequestID: requestID})
		return
	}

	needVad := 1
	if start.NeedVad != nil {
		needVad = *start.NeedVad
	}
	if needVad != 0 && needVad != 1 {
		log.Printf("asr stream needVad invalid user=%d requestId=%s needVad=%d", userID, requestID, needVad)
		_ = writeJSON(conn, streamServerMsg{Type: "error", Code: 400, Message: "needVad must be 0 or 1", RequestID: requestID})
		return
	}

	filterPunc := 0
	if start.FilterPunc != nil {
		filterPunc = *start.FilterPunc
	}
	if filterPunc < 0 || filterPunc > 2 {
		log.Printf("asr stream filterPunc invalid user=%d requestId=%s filterPunc=%d", userID, requestID, filterPunc)
		_ = writeJSON(conn, streamServerMsg{Type: "error", Code: 400, Message: "filterPunc must be 0..2", RequestID: requestID})
		return
	}

	if strings.ToLower(strings.TrimSpace(h.cfg.AsrMode)) != "tencent" {
		log.Printf("asr stream disabled user=%d requestId=%s asrMode=%q", userID, requestID, h.cfg.AsrMode)
		_ = writeJSON(conn, streamServerMsg{
			Type:      "error",
			Code:      400,
			Message:   "asr streaming requires ASR_MODE=tencent",
			VoiceID:   voiceID,
			RequestID: requestID,
		})
		return
	}

	log.Printf("asr stream start user=%d requestId=%s engine=%s format=%s voiceId=%s needVad=%d filterPunc=%d", userID, requestID, engine, format, voiceID, needVad, filterPunc)

	up, err := newTencentRealtimeConn(ctx, h.cfg, tencentRealtimeConfig{
		EngineModelType: engine,
		VoiceID:         voiceID,
		NeedVad:         needVad,
		FilterPunc:      filterPunc,
	})
	if err != nil {
		log.Printf("asr stream upstream connect failed user=%d requestId=%s voiceId=%s err=%v", userID, requestID, voiceID, err)
		_ = writeJSON(conn, streamServerMsg{Type: "error", Code: 502, Message: "connect upstream failed", VoiceID: voiceID, RequestID: requestID})
		return
	}
	defer up.Close()

	_ = writeJSON(conn, streamServerMsg{Type: "ready", VoiceID: voiceID, RequestID: requestID})

	frames := make(chan []byte, 64)
	endSignal := make(chan struct{})
	var clientEnded atomic.Bool

	readErr := make(chan error, 1)
	go func() {
		readErr <- readClientAudioLoop(ctx, conn, frames, endSignal, &clientEnded)
	}()

	sendErr := make(chan error, 1)
	go func() {
		sendErr <- up.SendLoop(ctx, frames, endSignal, &clientEnded)
	}()

	forwardErr := make(chan error, 1)
	go func() {
		forwardErr <- forwardTencentResults(ctx, up, conn)
	}()

	select {
	case err := <-readErr:
		if err != nil && !errors.Is(err, context.Canceled) {
			log.Printf("asr stream client read ended user=%d requestId=%s voiceId=%s err=%v", userID, requestID, voiceID, err)
		}
	case err := <-sendErr:
		if err != nil && !errors.Is(err, context.Canceled) {
			log.Printf("asr stream upstream send ended user=%d requestId=%s voiceId=%s err=%v", userID, requestID, voiceID, err)
		}
	case err := <-forwardErr:
		if err != nil && !errors.Is(err, context.Canceled) {
			log.Printf("asr stream upstream recv ended user=%d requestId=%s voiceId=%s err=%v", userID, requestID, voiceID, err)
		}
	case <-ctx.Done():
	}
}

func (h *StreamHandler) mustUserID(c *gin.Context) (uint64, bool) {
	access := strings.TrimSpace(strings.TrimPrefix(c.GetHeader("Authorization"), "Bearer"))
	if access == "" {
		access = strings.TrimSpace(strings.TrimPrefix(c.GetHeader("Authorization"), "Bearer "))
	}
	userID, ok, err := h.tokenRepo.ParseAccessToken(strings.TrimSpace(access))
	if err != nil {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "invalid access token"})
		return 0, false
	}
	if !ok || userID == 0 {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "missing access token"})
		return 0, false
	}
	return userID, true
}

func (h *StreamHandler) tryAcquireUserStream(userID uint64) bool {
	v, _ := activeStreams.LoadOrStore(userID, new(int32))
	p := v.(*int32)
	if atomic.AddInt32(p, 1) > 1 { // MVP：同一用户只允许 1 个并发流
		atomic.AddInt32(p, -1)
		return false
	}
	return true
}

func (h *StreamHandler) releaseUserStream(userID uint64) {
	v, ok := activeStreams.Load(userID)
	if !ok {
		return
	}
	p := v.(*int32)
	if atomic.AddInt32(p, -1) <= 0 {
		activeStreams.Delete(userID)
	}
}

func readStartMsg(conn *websocket.Conn) (streamStartMsg, error) {
	_ = conn.SetReadDeadline(time.Now().Add(6 * time.Second))
	mt, b, err := conn.ReadMessage()
	if err != nil {
		return streamStartMsg{}, err
	}
	if mt != websocket.TextMessage {
		return streamStartMsg{}, errors.New("start must be text")
	}
	var msg streamStartMsg
	if err := json.Unmarshal(b, &msg); err != nil {
		return streamStartMsg{}, err
	}
	if strings.ToLower(strings.TrimSpace(msg.Type)) != "start" {
		return streamStartMsg{}, errors.New("missing start type")
	}
	if strings.TrimSpace(msg.Format) == "" {
		msg.Format = "pcm"
	}
	if strings.TrimSpace(msg.EngineType) == "" {
		msg.EngineType = "16k_zh"
	}
	_ = conn.SetReadDeadline(time.Time{})
	return msg, nil
}

func readClientAudioLoop(
	ctx context.Context,
	conn *websocket.Conn,
	frames chan<- []byte,
	endSignal chan<- struct{},
	clientEnded *atomic.Bool,
) error {
	defer close(frames)

	_ = conn.SetReadDeadline(time.Time{})

	// 安全：限制单次 read message 的最大体积（避免内存打爆）
	conn.SetReadLimit(2 * 1024 * 1024)

	for {
		select {
		case <-ctx.Done():
			return ctx.Err()
		default:
		}

		mt, b, err := conn.ReadMessage()
		if err != nil {
			return err
		}

		switch mt {
		case websocket.BinaryMessage:
			if len(b) == 0 {
				continue
			}
			// 拷贝：gorilla 复用 buffer 的风险较小，但这里显式复制，避免后续并发意外
			cp := make([]byte, len(b))
			copy(cp, b)
			select {
			case frames <- cp:
			case <-ctx.Done():
				return ctx.Err()
			}
		case websocket.TextMessage:
			var m streamClientMsg
			if err := json.Unmarshal(b, &m); err != nil {
				continue
			}
			if strings.ToLower(strings.TrimSpace(m.Type)) == "end" {
				clientEnded.Store(true)
				close(endSignal)
				return nil
			}
		default:
			// ignore
		}
	}
}

func forwardTencentResults(ctx context.Context, up *tencentRealtimeConn, client *websocket.Conn) error {
	for {
		select {
		case <-ctx.Done():
			return ctx.Err()
		default:
		}
		msg, ok, err := up.ReadResult()
		if err != nil {
			return err
		}
		if !ok {
			return nil
		}
		if msg.Code != 0 {
			upMsg := strings.TrimSpace(msg.Message)
			if upMsg == "" {
				upMsg = "upstream error"
			}
			if len(upMsg) > 200 {
				upMsg = upMsg[:200]
			}
			_ = writeJSON(client, streamServerMsg{
				Type:    "error",
				Code:    msg.Code,
				Message: fmt.Sprintf("upstream error: %s", upMsg),
				VoiceID: msg.VoiceID,
			})
			return fmt.Errorf("upstream error code=%d message=%s", msg.Code, msg.Message)
		}

		if msg.Result != nil {
			_ = writeJSON(client, streamServerMsg{
				Type:      "result",
				Text:      msg.Result.VoiceTextStr,
				SliceType: msg.Result.SliceType,
				Final:     msg.Final,
				VoiceID:   msg.VoiceID,
				RequestID: msg.MessageID,
			})
		}

		if msg.Final == 1 {
			finalText := ""
			if msg.Result != nil {
				finalText = msg.Result.VoiceTextStr
			}
			_ = writeJSON(client, streamServerMsg{
				Type:      "final",
				Text:      finalText,
				VoiceID:   msg.VoiceID,
				RequestID: msg.MessageID,
			})
			_ = client.WriteControl(websocket.CloseMessage, websocket.FormatCloseMessage(websocket.CloseNormalClosure, "done"), time.Now().Add(1*time.Second))
			return nil
		}
	}
}

func writeJSON(conn *websocket.Conn, v any) error {
	b, err := json.Marshal(v)
	if err != nil {
		return err
	}
	_ = conn.SetWriteDeadline(time.Now().Add(3 * time.Second))
	return conn.WriteMessage(websocket.TextMessage, b)
}

func randomVoiceID() (string, error) {
	var b [8]byte
	if _, err := rand.Read(b[:]); err != nil {
		return "", err
	}
	// 16 hex chars
	return hex.EncodeToString(b[:]), nil
}
