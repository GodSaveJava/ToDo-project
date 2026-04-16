package store

import (
	"context"
	"errors"
	"sync"
	"time"
)

type Memory struct {
	mu sync.Mutex
	m  map[string]memItem
}

type memItem struct {
	value     string
	expiresAt time.Time
}

func NewMemory() *Memory {
	return &Memory{m: make(map[string]memItem)}
}

func (s *Memory) Get(ctx context.Context, key string) (string, error) {
	_ = ctx
	s.mu.Lock()
	defer s.mu.Unlock()
	s.cleanupLocked(time.Now())

	it, ok := s.m[key]
	if !ok {
		return "", errors.New("not found")
	}
	return it.value, nil
}

func (s *Memory) Set(ctx context.Context, key string, value string, ttl time.Duration) error {
	_ = ctx
	s.mu.Lock()
	defer s.mu.Unlock()
	expiresAt := time.Time{}
	if ttl > 0 {
		expiresAt = time.Now().Add(ttl)
	}
	s.m[key] = memItem{value: value, expiresAt: expiresAt}
	return nil
}

func (s *Memory) Del(ctx context.Context, key string) error {
	_ = ctx
	s.mu.Lock()
	defer s.mu.Unlock()
	delete(s.m, key)
	return nil
}

func (s *Memory) Exists(ctx context.Context, key string) (bool, error) {
	_ = ctx
	s.mu.Lock()
	defer s.mu.Unlock()
	s.cleanupLocked(time.Now())
	_, ok := s.m[key]
	return ok, nil
}

func (s *Memory) Incr(ctx context.Context, key string, ttl time.Duration) (int64, error) {
	_ = ctx
	s.mu.Lock()
	defer s.mu.Unlock()
	s.cleanupLocked(time.Now())

	it, ok := s.m[key]
	var n int64
	if ok {
		// 尽量简单：把 value 当十进制 int64
		for _, ch := range it.value {
			if ch < '0' || ch > '9' {
				n = 0
				break
			}
			n = n*10 + int64(ch-'0')
		}
	}
	n++

	expiresAt := it.expiresAt
	if !ok || it.expiresAt.IsZero() {
		if ttl > 0 {
			expiresAt = time.Now().Add(ttl)
		}
	}
	s.m[key] = memItem{value: itoa(n), expiresAt: expiresAt}
	return n, nil
}

func (s *Memory) cleanupLocked(now time.Time) {
	for k, it := range s.m {
		if !it.expiresAt.IsZero() && now.After(it.expiresAt) {
			delete(s.m, k)
		}
	}
}

func itoa(n int64) string {
	if n == 0 {
		return "0"
	}
	var buf [32]byte
	i := len(buf)
	for n > 0 {
		i--
		buf[i] = byte('0' + (n % 10))
		n /= 10
	}
	return string(buf[i:])
}

var _ KV = (*Memory)(nil)

