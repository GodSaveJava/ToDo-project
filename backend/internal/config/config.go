package config

import (
	"errors"
	"os"
	"strconv"
	"strings"

	"github.com/joho/godotenv"
)

type Config struct {
	Port int

	StorageMode string

	MySQLDSN string

	RedisAddr     string
	RedisPassword string
	RedisDB       int

	LlmMode         string
	DashscopeAPIKey string
	LlmModel        string

	JWTSecret             string
	AccessTokenTTLMin     int
	RefreshTokenTTLDays   int
	AsrMode               string
	TencentAsrAppID       string
	SmsCooldownSeconds    int
	SmsCodeTTLSeconds     int
	SmsIPWindowSeconds    int
	SmsIPMaxSend          int
	SmsVerifyMaxAttempts  int
	SmsMode               string
	TencentSecretID       string
	TencentSecretKey      string
	AliyunAccessKeyID     string
	AliyunAccessKeySecret string
	AliyunSmsSignName     string
	AliyunSmsTemplateCode string
	AliyunSmsRegion       string
	AliyunPnvsSchemeName  string

	TrustedProxiesRaw string
}

func Load() (Config, error) {
	// 允许没有 .env（比如容器环境）。
	// 为了降低本地开发踩坑成本：既支持从仓库根目录运行（./.env），也支持从 backend 目录运行（../.env 或 ./ .env）。
	// 注意：godotenv.Load 不会覆盖已存在的进程环境变量。
	// 为避免本机/CI 环境里残留的旧变量（例如 SMS_MODE=mock）导致 .env 无法生效，这里使用 Overload。
	// 优先级：../.env < ./.env（当前目录的 .env 覆盖上级 .env）。
	_ = godotenv.Overload("../.env")
	_ = godotenv.Overload(".env")

	cfg := Config{
		Port:                  getInt("PORT", 8080),
		StorageMode:           strings.ToLower(strings.TrimSpace(getString("STORAGE_MODE", ""))),
		MySQLDSN:              os.Getenv("MYSQL_DSN"),
		RedisAddr:             os.Getenv("REDIS_ADDR"),
		RedisPassword:         os.Getenv("REDIS_PASSWORD"),
		RedisDB:               getInt("REDIS_DB", 0),
		LlmMode:               strings.ToLower(strings.TrimSpace(getString("LLM_MODE", "mock"))),
		DashscopeAPIKey:       strings.TrimSpace(os.Getenv("DASHSCOPE_API_KEY")),
		LlmModel:              strings.TrimSpace(getString("LLM_MODEL", "qwen-plus-character")),
		JWTSecret:             strings.TrimSpace(os.Getenv("JWT_SECRET")),
		AccessTokenTTLMin:     getInt("ACCESS_TOKEN_TTL_MINUTES", 30),
		RefreshTokenTTLDays:   getInt("REFRESH_TOKEN_TTL_DAYS", 30),
		AsrMode:               strings.ToLower(strings.TrimSpace(getString("ASR_MODE", "mock"))),
		TencentAsrAppID:       strings.TrimSpace(os.Getenv("TENCENT_ASR_APP_ID")),
		SmsCooldownSeconds:    getInt("SMS_COOLDOWN_SECONDS", 60),
		SmsCodeTTLSeconds:     getInt("SMS_CODE_TTL_SECONDS", 300),
		SmsIPWindowSeconds:    getInt("SMS_IP_WINDOW_SECONDS", 600),
		SmsIPMaxSend:          getInt("SMS_IP_MAX_SEND", 10),
		SmsVerifyMaxAttempts:  getInt("SMS_VERIFY_MAX_ATTEMPTS", 5),
		SmsMode:               strings.ToLower(strings.TrimSpace(getString("SMS_MODE", "mock"))),
		TencentSecretID:       strings.TrimSpace(os.Getenv("TENCENT_SECRET_ID")),
		TencentSecretKey:      strings.TrimSpace(os.Getenv("TENCENT_SECRET_KEY")),
		AliyunAccessKeyID:     strings.TrimSpace(os.Getenv("ALIYUN_ACCESS_KEY_ID")),
		AliyunAccessKeySecret: strings.TrimSpace(os.Getenv("ALIYUN_ACCESS_KEY_SECRET")),
		AliyunSmsSignName:     strings.TrimSpace(os.Getenv("ALIYUN_SMS_SIGN_NAME")),
		AliyunSmsTemplateCode: strings.TrimSpace(os.Getenv("ALIYUN_SMS_TEMPLATE_CODE")),
		AliyunSmsRegion:       strings.TrimSpace(getString("ALIYUN_SMS_REGION", "cn-hangzhou")),
		AliyunPnvsSchemeName:  strings.TrimSpace(os.Getenv("ALIYUN_PNVS_SCHEME_NAME")),
		TrustedProxiesRaw:     strings.TrimSpace(getString("TRUSTED_PROXIES", "127.0.0.1,::1")),
	}

	if err := ValidateJWTSecret(cfg.JWTSecret); err != nil {
		return Config{}, err
	}

	if cfg.StorageMode == "" {
		if strings.TrimSpace(cfg.MySQLDSN) == "" {
			cfg.StorageMode = "memory"
		} else {
			cfg.StorageMode = "mysql"
		}
	}
	if cfg.StorageMode != "memory" && cfg.StorageMode != "mysql" {
		return Config{}, errors.New("STORAGE_MODE must be memory or mysql")
	}

	if cfg.StorageMode == "mysql" {
		if strings.TrimSpace(cfg.MySQLDSN) == "" {
			return Config{}, errors.New("MYSQL_DSN is required when STORAGE_MODE=mysql")
		}
		if strings.TrimSpace(cfg.RedisAddr) == "" {
			return Config{}, errors.New("REDIS_ADDR is required when STORAGE_MODE=mysql")
		}
	}

	if cfg.AsrMode != "mock" && cfg.AsrMode != "tencent" {
		return Config{}, errors.New("ASR_MODE must be mock or tencent")
	}
	if cfg.AsrMode == "tencent" {
		if cfg.TencentSecretID == "" || cfg.TencentSecretKey == "" || cfg.TencentAsrAppID == "" {
			return Config{}, errors.New("TENCENT_SECRET_ID/TENCENT_SECRET_KEY/TENCENT_ASR_APP_ID are required when ASR_MODE=tencent")
		}
	}

	if cfg.SmsMode != "mock" && cfg.SmsMode != "aliyun" {
		return Config{}, errors.New("SMS_MODE must be mock or aliyun")
	}
	if cfg.SmsMode == "aliyun" {
		if cfg.AliyunAccessKeyID == "" ||
			cfg.AliyunAccessKeySecret == "" ||
			cfg.AliyunSmsSignName == "" ||
			cfg.AliyunSmsTemplateCode == "" {
			return Config{}, errors.New("aliyun sms env vars are required when SMS_MODE=aliyun")
		}
	}

	if cfg.LlmMode != "mock" && cfg.LlmMode != "bailian" {
		return Config{}, errors.New("LLM_MODE must be mock or bailian")
	}
	if cfg.LlmMode == "bailian" {
		if cfg.DashscopeAPIKey == "" {
			return Config{}, errors.New("DASHSCOPE_API_KEY is required when LLM_MODE=bailian")
		}
		if strings.TrimSpace(cfg.LlmModel) == "" {
			return Config{}, errors.New("LLM_MODEL is required when LLM_MODE=bailian")
		}
	}

	return cfg, nil
}

func ValidateJWTSecret(secret string) error {
	trimmed := strings.TrimSpace(secret)
	if trimmed == "" {
		return errors.New("JWT_SECRET is required")
	}
	if len(trimmed) < 32 {
		return errors.New("JWT_SECRET is too weak")
	}

	normalized := strings.ToLower(strings.NewReplacer("-", "", "_", "", " ", "").Replace(trimmed))
	for _, marker := range []string{
		"changeme",
		"default",
		"jwtsecret",
		"pleasechangeme",
		"secret",
		"supersecret",
		"yourjwtsecret",
		"yourjwtsecrethere",
	} {
		if strings.Contains(normalized, marker) {
			return errors.New("JWT_SECRET is too weak")
		}
	}
	return nil
}

func getString(key, fallback string) string {
	v := strings.TrimSpace(os.Getenv(key))
	if v == "" {
		return fallback
	}
	return v
}

func getInt(key string, fallback int) int {
	raw := strings.TrimSpace(os.Getenv(key))
	if raw == "" {
		return fallback
	}
	n, err := strconv.Atoi(raw)
	if err != nil {
		return fallback
	}
	return n
}
