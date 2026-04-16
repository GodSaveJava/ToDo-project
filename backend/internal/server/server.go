package server

import (
	"database/sql"
	"fmt"
	"net/http"

	"chatflow-backend/internal/auth"
	"chatflow-backend/internal/config"
	"chatflow-backend/internal/sms"
	"chatflow-backend/internal/store"

	"github.com/gin-gonic/gin"
)

type Server struct {
	cfg config.Config
	r   *gin.Engine
}

func New(cfg config.Config) (*Server, error) {
	db, err := sql.Open("mysql", cfg.MySQLDSN)
	if err != nil {
		return nil, err
	}
	if err := db.Ping(); err != nil {
		return nil, err
	}

	redis := store.NewRedis(cfg)

	userRepo := auth.NewUserRepo(db)
	tokenRepo := auth.NewTokenRepo(db, cfg.JWTSecret)

	var smsSender sms.Sender
	switch cfg.SmsMode {
	case "tencent":
		smsSender = sms.NewTencentSender(cfg)
	default:
		smsSender = sms.NewMockSender()
	}

	authSvc := auth.NewService(cfg, userRepo, tokenRepo, redis, smsSender)
	authHandler := auth.NewHandler(authSvc)

	r := gin.New()
	r.Use(gin.Recovery())
	r.Use(gin.Logger())

	r.GET("/healthz", func(c *gin.Context) {
		c.JSON(http.StatusOK, gin.H{"ok": true})
	})

	v1 := r.Group("/v1")
	{
		a := v1.Group("/auth")
		{
			a.POST("/sms/send", authHandler.SendSms)
			a.POST("/sms/verify", authHandler.VerifySms)
			a.POST("/refresh", authHandler.Refresh)
			a.POST("/logout", authHandler.Logout)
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

