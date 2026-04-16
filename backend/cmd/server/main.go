package main

import (
	"log"

	"chatflow-backend/internal/config"
	"chatflow-backend/internal/server"
)

func main() {
	cfg, err := config.Load()
	if err != nil {
		log.Fatalf("config load failed: %v", err)
	}

	srv, err := server.New(cfg)
	if err != nil {
		log.Fatalf("server init failed: %v", err)
	}

	log.Printf("listening on :%d", cfg.Port)
	if err := srv.Run(); err != nil {
		log.Fatalf("server run failed: %v", err)
	}
}

