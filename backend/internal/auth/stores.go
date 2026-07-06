package auth

import (
	"context"
	"database/sql"
	"sync"
	"time"
)

type UserStore interface {
	UpsertByPhone(ctx context.Context, phone string) (uint64, error)
}

type RefreshTokenStore interface {
	StoreRefreshToken(ctx context.Context, userID uint64, tokenHash string, expiresAt time.Time) error
	ConsumeRefreshToken(ctx context.Context, tokenHash string) (uint64, bool, error)
	RevokeRefreshToken(ctx context.Context, tokenHash string) error
}

// ─── MySQL implementations ────────────────────────────────────────────────

type MySQLUserStore struct {
	db *sql.DB
}

func NewMySQLUserStore(db *sql.DB) *MySQLUserStore {
	return &MySQLUserStore{db: db}
}

func (r *MySQLUserStore) UpsertByPhone(ctx context.Context, phone string) (uint64, error) {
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

	var existing uint64
	if err := r.db.QueryRowContext(ctx, `SELECT id FROM users WHERE phone=?`, phone).Scan(&existing); err != nil {
		return 0, err
	}
	return existing, nil
}

type MySQLRefreshTokenStore struct {
	db *sql.DB
}

func NewMySQLRefreshTokenStore(db *sql.DB) *MySQLRefreshTokenStore {
	return &MySQLRefreshTokenStore{db: db}
}

func (r *MySQLRefreshTokenStore) StoreRefreshToken(ctx context.Context, userID uint64, tokenHash string, expiresAt time.Time) error {
	_, err := r.db.ExecContext(
		ctx,
		`INSERT INTO refresh_tokens(user_id, token_hash, revoked, expires_at) VALUES(?, ?, 0, ?)`,
		userID,
		tokenHash,
		expiresAt,
	)
	return err
}

func (r *MySQLRefreshTokenStore) ConsumeRefreshToken(ctx context.Context, tokenHash string) (uint64, bool, error) {
	res, err := r.db.ExecContext(
		ctx,
		`UPDATE refresh_tokens SET revoked=1 WHERE token_hash=? AND revoked=0 AND expires_at > ?`,
		tokenHash,
		time.Now().UTC(),
	)
	if err != nil {
		return 0, false, err
	}
	affected, err := res.RowsAffected()
	if err != nil {
		return 0, false, err
	}
	if affected == 0 {
		return 0, false, nil
	}

	var userID uint64
	err = r.db.QueryRowContext(
		ctx,
		`SELECT user_id FROM refresh_tokens WHERE token_hash=?`,
		tokenHash,
	).Scan(&userID)
	if err != nil {
		return 0, false, err
	}
	return userID, true, nil
}

func (r *MySQLRefreshTokenStore) RevokeRefreshToken(ctx context.Context, tokenHash string) error {
	_, err := r.db.ExecContext(
		ctx,
		`UPDATE refresh_tokens SET revoked=1 WHERE token_hash=?`,
		tokenHash,
	)
	return err
}

// ─── Memory implementations ───────────────────────────────────────────────

type MemoryUserStore struct {
	mu      sync.Mutex
	next    uint64
	byPhone map[string]uint64
}

func NewMemoryUserStore() *MemoryUserStore {
	return &MemoryUserStore{
		next:    1,
		byPhone: make(map[string]uint64),
	}
}

func (s *MemoryUserStore) UpsertByPhone(ctx context.Context, phone string) (uint64, error) {
	_ = ctx
	s.mu.Lock()
	defer s.mu.Unlock()
	if id, ok := s.byPhone[phone]; ok {
		return id, nil
	}
	id := s.next
	s.next++
	s.byPhone[phone] = id
	return id, nil
}

type MemoryRefreshTokenStore struct {
	mu sync.Mutex
	m  map[string]memRT
}

type memRT struct {
	userID    uint64
	revoked   bool
	expiresAt time.Time
}

func NewMemoryRefreshTokenStore() *MemoryRefreshTokenStore {
	return &MemoryRefreshTokenStore{m: make(map[string]memRT)}
}

func (s *MemoryRefreshTokenStore) StoreRefreshToken(ctx context.Context, userID uint64, tokenHash string, expiresAt time.Time) error {
	_ = ctx
	s.mu.Lock()
	defer s.mu.Unlock()
	s.m[tokenHash] = memRT{userID: userID, revoked: false, expiresAt: expiresAt}
	return nil
}

func (s *MemoryRefreshTokenStore) ConsumeRefreshToken(ctx context.Context, tokenHash string) (uint64, bool, error) {
	_ = ctx
	s.mu.Lock()
	defer s.mu.Unlock()
	it, ok := s.m[tokenHash]
	if !ok {
		return 0, false, nil
	}
	if it.revoked {
		return 0, false, nil
	}
	if time.Now().After(it.expiresAt) {
		return 0, false, nil
	}
	it.revoked = true
	s.m[tokenHash] = it
	return it.userID, true, nil
}

func (s *MemoryRefreshTokenStore) RevokeRefreshToken(ctx context.Context, tokenHash string) error {
	_ = ctx
	s.mu.Lock()
	defer s.mu.Unlock()
	it, ok := s.m[tokenHash]
	if !ok {
		return nil
	}
	it.revoked = true
	s.m[tokenHash] = it
	return nil
}
