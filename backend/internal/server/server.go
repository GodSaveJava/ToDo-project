package server

import (
	"database/sql"
	"fmt"
	"net/http"
	"strings"
	"time"

	"chatflow-backend/internal/asr"
	"chatflow-backend/internal/auth"
	"chatflow-backend/internal/coaching"
	"chatflow-backend/internal/config"
	"chatflow-backend/internal/data"
	"chatflow-backend/internal/llm"
	"chatflow-backend/internal/sms"
	"chatflow-backend/internal/store"

	"github.com/gin-gonic/gin"
	_ "github.com/go-sql-driver/mysql"
)

type Server struct {
	cfg config.Config
	r   *gin.Engine
}

func New(cfg config.Config) (*Server, error) {
	var (
		kv           store.KV
		userStore    auth.UserStore
		refreshStore auth.RefreshTokenStore
		taskStore    data.TaskStore
		chatStore    data.ChatStore
	)

	if cfg.StorageMode == "mysql" {
		db, err := sql.Open("mysql", cfg.MySQLDSN)
		if err != nil {
			return nil, err
		}
		db.SetConnMaxLifetime(30 * time.Minute)
		db.SetMaxOpenConns(10)
		db.SetMaxIdleConns(10)
		if err := db.Ping(); err != nil {
			return nil, err
		}
		redisKV, err := store.NewRedis(cfg)
		if err != nil {
			return nil, fmt.Errorf("redis connect failed: %w", err)
		}
		kv = redisKV
		userStore = auth.NewMySQLUserStore(db)
		refreshStore = auth.NewMySQLRefreshTokenStore(db)
		taskStore = data.NewMySQLTaskStore(db)
		chatStore = data.NewMySQLChatStore(db)
	} else {
		kv = store.NewMemory()
		userStore = auth.NewMemoryUserStore()
		refreshStore = auth.NewMemoryRefreshTokenStore()
		taskStore = data.NewMemoryTaskStore()
		chatStore = data.NewMemoryChatStore()
	}

	tokenRepo := auth.NewTokenRepo(cfg.JWTSecret, refreshStore)

	var smsSender sms.Verifier
	switch cfg.SmsMode {
	case "aliyun":
		ali, err := sms.NewAliyunSmsVerifySender(cfg)
		if err != nil {
			return nil, err
		}
		smsSender = ali
	default:
		smsSender = sms.NewMockSender()
	}

	authSvc := auth.NewService(cfg, userStore, tokenRepo, kv, smsSender)
	authHandler := auth.NewHandler(authSvc)

	var asrSvc asr.Service
	switch cfg.AsrMode {
	case "tencent":
		asrSvc = asr.NewTencentFlashService(cfg)
	default:
		asrSvc = asr.NewMockService()
	}
	asrHandler := asr.NewHandler(asrSvc, tokenRepo)
	asrStreamHandler := asr.NewStreamHandler(cfg, tokenRepo)

	llmSvc := llm.NewService(cfg)
	llmHandler := llm.NewHandler(llmSvc, tokenRepo)
	dataHandler := data.NewHandler(taskStore, chatStore, tokenRepo)
	coachingSvc := coaching.NewService(kv, taskStore, llmSvc)
	coachingHandler := coaching.NewHandler(coachingSvc, tokenRepo)

	r := gin.New()
	r.Use(gin.Recovery())
	r.Use(gin.Logger())

	// 安全：不要信任所有代理。默认仅信任本机回环（便于 adb reverse / 本地反代）。
	// 如需在生产环境（例如 Nginx / SLB）中使用 X-Forwarded-For，请配置 TRUSTED_PROXIES。
	if strings.EqualFold(strings.TrimSpace(cfg.TrustedProxiesRaw), "none") || strings.TrimSpace(cfg.TrustedProxiesRaw) == "" {
		_ = r.SetTrustedProxies(nil) // disable trusted proxies feature
	} else {
		parts := strings.Split(cfg.TrustedProxiesRaw, ",")
		out := make([]string, 0, len(parts))
		for _, p := range parts {
			p = strings.TrimSpace(p)
			if p != "" {
				out = append(out, p)
			}
		}
		if err := r.SetTrustedProxies(out); err != nil {
			return nil, err
		}
	}

	r.GET("/healthz", func(c *gin.Context) {
		c.JSON(http.StatusOK, gin.H{"ok": true})
	})

	v1 := r.Group("/v1")
	{
		// OpenAI-compatible chat completions endpoint (protected by our access token).
		v1.POST("/chat/completions", llmHandler.ChatCompletions)

		a := v1.Group("/auth")
		{
			a.POST("/sms/send", authHandler.SendSms)
			a.POST("/sms/verify", authHandler.VerifySms)
			a.POST("/refresh", authHandler.Refresh)
			a.POST("/logout", authHandler.Logout)
		}

		as := v1.Group("/asr")
		{
			as.POST("/transcribe", asrHandler.Transcribe)
			as.GET("/stream", asrStreamHandler.Stream)
		}

		t := v1.Group("/tasks")
		{
			t.GET("", dataHandler.ListTasks)
			t.POST("", dataHandler.CreateTask)
			t.PATCH("/:id", dataHandler.UpdateTask)
			t.DELETE("/:id", dataHandler.DeleteTask)
		}

		ch := v1.Group("/chat/messages")
		{
			ch.GET("", dataHandler.ListChatMessages)
			ch.POST("", dataHandler.CreateChatMessage)
			ch.DELETE("", dataHandler.ClearChatMessages)
		}

		coach := v1.Group("/coaching")
		{
			coach.GET("/profile", coachingHandler.GetProfile)
			coach.PUT("/profile", coachingHandler.SaveProfile)
			coach.POST("/analyze", coachingHandler.Analyze)
			coach.GET("/done-summary", coachingHandler.DoneSummary)
		}
	}

	return &Server{
		cfg: cfg,
		r:   r,
	}, nil
}

func (s *Server) Run() error {
	addr := fmt.Sprintf(":%d", s.cfg.Port)
	return s.r.Run(addr)
}
