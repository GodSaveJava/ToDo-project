package auth

import (
	"context"
	"database/sql"
	"time"
)

type UserRepo struct {
	db *sql.DB
}

func NewUserRepo(db *sql.DB) *UserRepo {
	return &UserRepo{db: db}
}

func (r *UserRepo) UpsertByPhone(ctx context.Context, phone string) (uint64, error) {
	// 尝试插入；若已存在则更新 last_login_at
	res, err := r.db.ExecContext(
		ctx,
		`INSERT INTO users(phone, last_login_at) VALUES(?, ?) 
		 ON DUPLICATE KEY UPDATE last_login_at=VALUES(last_login_at)`,
		phone,
		time.Now(),
	)
	if err != nil {
		return 0, err
	}
	id, err := res.LastInsertId()
	if err == nil && id > 0 {
		return uint64(id), nil
	}

	// 已存在：查 id
	var existing uint64
	if err := r.db.QueryRowContext(ctx, `SELECT id FROM users WHERE phone=?`, phone).Scan(&existing); err != nil {
		return 0, err
	}
	return existing, nil
}

type TokenRepo struct {
	db        *sql.DB
	hashSalt  string
}

func NewTokenRepo(db *sql.DB, hashSalt string) *TokenRepo {
	return &TokenRepo{db: db, hashSalt: hashSalt}
}

func (r *TokenRepo) StoreRefreshToken(ctx context.Context, userID uint64, tokenHash string, expiresAt time.Time) error {
	_, err := r.db.ExecContext(
		ctx,
		`INSERT INTO refresh_tokens(user_id, token_hash, revoked, expires_at) VALUES(?, ?, 0, ?)`,
		userID,
		tokenHash,
		expiresAt,
	)
	return err
}

func (r *TokenRepo) ValidateRefreshToken(ctx context.Context, tokenHash string) (uint64, bool, error) {
	var userID uint64
	var revoked bool
	var expiresAt time.Time
	err := r.db.QueryRowContext(
		ctx,
		`SELECT user_id, revoked, expires_at FROM refresh_tokens WHERE token_hash=?`,
		tokenHash,
	).Scan(&userID, &revoked, &expiresAt)
	if err == sql.ErrNoRows {
		return 0, false, nil
	}
	if err != nil {
		return 0, false, err
	}
	if revoked {
		return 0, false, nil
	}
	if time.Now().After(expiresAt) {
		return 0, false, nil
	}
	return userID, true, nil
}

func (r *TokenRepo) RevokeRefreshToken(ctx context.Context, tokenHash string) error {
	_, err := r.db.ExecContext(
		ctx,
		`UPDATE refresh_tokens SET revoked=1 WHERE token_hash=?`,
		tokenHash,
	)
	return err
}

