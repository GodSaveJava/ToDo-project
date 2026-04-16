package auth

import "time"

type SendSmsRequest struct {
	Phone string `json:"phone"`
}

type SendSmsResponse struct {
	Success           bool   `json:"success"`
	RetryAfterSeconds int    `json:"retryAfterSeconds"`
	Message           string `json:"message,omitempty"`
}

type VerifySmsRequest struct {
	Phone string `json:"phone"`
	Code  string `json:"code"`
}

type VerifySmsResponse struct {
	AccessToken  string    `json:"accessToken"`
	RefreshToken string    `json:"refreshToken"`
	UserID       string    `json:"userId"`
	ExpiresAt    time.Time `json:"expiresAt"`
}

type RefreshRequest struct {
	RefreshToken string `json:"refreshToken"`
}

type RefreshResponse struct {
	AccessToken  string    `json:"accessToken"`
	RefreshToken string    `json:"refreshToken"`
	ExpiresAt    time.Time `json:"expiresAt"`
}

type LogoutRequest struct {
	RefreshToken string `json:"refreshToken"`
}

