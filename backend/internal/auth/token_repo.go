package auth

import (
	"context"
	"time"
)

type TokenRepo struct {
	secret  string
	refresh RefreshTokenStore
}

func NewTokenRepo(secret string, refresh RefreshTokenStore) *TokenRepo {
	return &TokenRepo{
		secret:  secret,
		refresh: refresh,
	}
}

func (r *TokenRepo) StoreRefreshToken(ctx context.Context, userID uint64, tokenHash string, expiresAt time.Time) error {
	return r.refresh.StoreRefreshToken(ctx, userID, tokenHash, expiresAt)
}

func (r *TokenRepo) ValidateRefreshToken(ctx context.Context, tokenHash string) (uint64, bool, error) {
	return r.refresh.ValidateRefreshToken(ctx, tokenHash)
}

func (r *TokenRepo) RevokeRefreshToken(ctx context.Context, tokenHash string) error {
	return r.refresh.RevokeRefreshToken(ctx, tokenHash)
}

