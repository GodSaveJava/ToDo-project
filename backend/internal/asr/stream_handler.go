package asr

import (
	"context"
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"errors"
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
		_ = writeJSON(conn, streamServerMsg{Type: "error", Code: 400, Message: "invalid start message"})
		return
	}

	engine := NormalizeEngineType(start.EngineType)
	format, err := NormalizeFormat(start.Format)
	if err != nil {
		_ = writeJSON(conn, streamServerMsg{Type: "error", Code: 400, Message: err.Error()})
		return
	}
	if format != "pcm" {
		_ = writeJSON(conn, streamServerMsg{Type: "error", Code: 400, Message: "streaming only supports pcm"})
		return
	}

	voiceID := strings.TrimSpace(start.VoiceID)
	if voiceID == "" {
		voiceID, err = randomVoiceID()
		if err != nil {
			_ = writeJSON(conn, streamServerMsg{Type: "error", Code: 500, Message: "generate voiceId failed"})
			return
		}
	}
	if len(voiceID) != 16 {
		_ = writeJSON(conn, streamServerMsg{Type: "error", Code: 400, Message: "voiceId must be 16 chars"})
		return
	}

	needVad := 1
	if start.NeedVad != nil {
		needVad = *start.NeedVad
	}
	if needVad != 0 && needVad != 1 {
		_ = writeJSON(conn, streamServerMsg{Type: "error", Code: 400, Message: "needVad must be 0 or 1"})
		return
	}

	filterPunc := 0
	if start.FilterPunc != nil {
		filterPunc = *start.FilterPunc
	}
	if filterPunc < 0 || filterPunc > 2 {
		_ = writeJSON(conn, streamServerMsg{Type: "error", Code: 400, Message: "filterPunc must be 0..2"})
		return
	}

	if strings.ToLower(strings.TrimSpace(h.cfg.AsrMode)) != "tencent" {
		_ = writeJSON(conn, streamServerMsg{Type: "error", Code: 400, Message: "asr streaming requires ASR_MODE=tencent"})
		return
	}

	up, err := newTencentRealtimeConn(ctx, h.cfg, tencentRealtimeConfig{
		EngineModelType: engine,
		VoiceID:         voiceID,
		NeedVad:         needVad,
		FilterPunc:      filterPunc,
	})
	if err != nil {
		log.Printf("asr stream upstream connect failed user=%d err=%v", userID, err)
		_ = writeJSON(conn, streamServerMsg{Type: "error", Code: 502, Message: "connect upstream failed"})
		return
	}
	defer up.Close()

	_ = writeJSON(conn, streamServerMsg{Type: "ready", VoiceID: voiceID})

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
			log.Printf("asr stream client read ended user=%d err=%v", userID, err)
		}
	case err := <-sendErr:
		if err != nil && !errors.Is(err, context.Canceled) {
			log.Printf("asr stream upstream send ended user=%d err=%v", userID, err)
		}
	case err := <-forwardErr:
		if err != nil && !errors.Is(err, context.Canceled) {
			log.Printf("asr stream upstream recv ended user=%d err=%v", userID, err)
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
			_ = writeJSON(client, streamServerMsg{
				Type:    "error",
				Code:    msg.Code,
				Message: "upstream error",
				VoiceID: msg.VoiceID,
			})
			return errors.New("upstream error")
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
			_ = writeJSON(client, streamServerMsg{Type: "final", VoiceID: msg.VoiceID})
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
