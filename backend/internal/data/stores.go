package data

import (
	"context"
	"database/sql"
	"errors"
	"sort"
	"sync"
	"time"
)

type Task struct {
	ID        uint64     `json:"id"`
	Title     string     `json:"title"`
	IsDone    bool       `json:"isDone"`
	DoneAt    *time.Time `json:"doneAt,omitempty"`
	CreatedAt time.Time  `json:"createdAt"`
	UpdatedAt time.Time  `json:"updatedAt"`
}

type ChatMessage struct {
	ID        uint64    `json:"id"`
	Role      string    `json:"role"`
	Text      string    `json:"text"`
	CreatedAt time.Time `json:"createdAt"`
}

type TaskStore interface {
	ListByUser(ctx context.Context, userID uint64) ([]Task, error)
	Create(ctx context.Context, userID uint64, title string) (Task, error)
	Update(ctx context.Context, userID uint64, id uint64, title *string, isDone *bool) (Task, error)
	Delete(ctx context.Context, userID uint64, id uint64) error
}

type ChatStore interface {
	ListByUser(ctx context.Context, userID uint64, limit int) ([]ChatMessage, error)
	Create(ctx context.Context, userID uint64, role string, text string, createdAt *time.Time) (ChatMessage, error)
	ClearByUser(ctx context.Context, userID uint64) error
}

// ===== MySQL =====

type MySQLTaskStore struct {
	db *sql.DB
}

func NewMySQLTaskStore(db *sql.DB) *MySQLTaskStore {
	return &MySQLTaskStore{db: db}
}

func (s *MySQLTaskStore) ListByUser(ctx context.Context, userID uint64) ([]Task, error) {
	rows, err := s.db.QueryContext(
		ctx,
		`SELECT id, title, is_done, done_at, created_at, updated_at
		 FROM tasks
		 WHERE user_id=?
		 ORDER BY is_done ASC, created_at ASC, id ASC`,
		userID,
	)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	out := make([]Task, 0, 32)
	for rows.Next() {
		var t Task
		var doneAt sql.NullTime
		if err := rows.Scan(&t.ID, &t.Title, &t.IsDone, &doneAt, &t.CreatedAt, &t.UpdatedAt); err != nil {
			return nil, err
		}
		if doneAt.Valid {
			v := doneAt.Time.UTC()
			t.DoneAt = &v
		}
		t.CreatedAt = t.CreatedAt.UTC()
		t.UpdatedAt = t.UpdatedAt.UTC()
		out = append(out, t)
	}
	return out, rows.Err()
}

func (s *MySQLTaskStore) Create(ctx context.Context, userID uint64, title string) (Task, error) {
	now := time.Now().UTC()
	res, err := s.db.ExecContext(
		ctx,
		`INSERT INTO tasks(user_id, title, is_done, created_at, updated_at) VALUES(?, ?, 0, ?, ?)`,
		userID, title, now, now,
	)
	if err != nil {
		return Task{}, err
	}
	id, err := res.LastInsertId()
	if err != nil {
		return Task{}, err
	}
	return Task{
		ID:        uint64(id),
		Title:     title,
		IsDone:    false,
		CreatedAt: now,
		UpdatedAt: now,
	}, nil
}

func (s *MySQLTaskStore) Update(ctx context.Context, userID uint64, id uint64, title *string, isDone *bool) (Task, error) {
	parts := make([]string, 0, 4)
	args := make([]any, 0, 6)
	if title != nil {
		parts = append(parts, "title=?")
		args = append(args, *title)
	}
	if isDone != nil {
		parts = append(parts, "is_done=?")
		args = append(args, *isDone)
		if *isDone {
			parts = append(parts, "done_at=?")
			args = append(args, time.Now().UTC())
		} else {
			parts = append(parts, "done_at=NULL")
		}
	}
	if len(parts) == 0 {
		return Task{}, errors.New("nothing to update")
	}
	parts = append(parts, "updated_at=?")
	args = append(args, time.Now().UTC())
	args = append(args, userID, id)

	q := `UPDATE tasks SET ` + joinComma(parts) + ` WHERE user_id=? AND id=?`
	res, err := s.db.ExecContext(ctx, q, args...)
	if err != nil {
		return Task{}, err
	}
	aff, _ := res.RowsAffected()
	if aff == 0 {
		return Task{}, sql.ErrNoRows
	}
	return s.getByID(ctx, userID, id)
}

func (s *MySQLTaskStore) Delete(ctx context.Context, userID uint64, id uint64) error {
	res, err := s.db.ExecContext(ctx, `DELETE FROM tasks WHERE user_id=? AND id=?`, userID, id)
	if err != nil {
		return err
	}
	aff, _ := res.RowsAffected()
	if aff == 0 {
		return sql.ErrNoRows
	}
	return nil
}

func (s *MySQLTaskStore) getByID(ctx context.Context, userID uint64, id uint64) (Task, error) {
	var t Task
	var doneAt sql.NullTime
	err := s.db.QueryRowContext(
		ctx,
		`SELECT id, title, is_done, done_at, created_at, updated_at
		 FROM tasks WHERE user_id=? AND id=?`,
		userID, id,
	).Scan(&t.ID, &t.Title, &t.IsDone, &doneAt, &t.CreatedAt, &t.UpdatedAt)
	if err != nil {
		return Task{}, err
	}
	if doneAt.Valid {
		v := doneAt.Time.UTC()
		t.DoneAt = &v
	}
	t.CreatedAt = t.CreatedAt.UTC()
	t.UpdatedAt = t.UpdatedAt.UTC()
	return t, nil
}

type MySQLChatStore struct {
	db *sql.DB
}

func NewMySQLChatStore(db *sql.DB) *MySQLChatStore {
	return &MySQLChatStore{db: db}
}

func (s *MySQLChatStore) ListByUser(ctx context.Context, userID uint64, limit int) ([]ChatMessage, error) {
	if limit <= 0 || limit > 500 {
		limit = 200
	}
	rows, err := s.db.QueryContext(
		ctx,
		`SELECT id, role, text, created_at
		 FROM (
		   SELECT id, role, text, created_at
		   FROM chat_messages
		   WHERE user_id=?
		   ORDER BY created_at DESC, id DESC
		   LIMIT ?
		 ) AS recent
		 ORDER BY created_at ASC, id ASC
		`,
		userID, limit,
	)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	out := make([]ChatMessage, 0, limit)
	for rows.Next() {
		var m ChatMessage
		if err := rows.Scan(&m.ID, &m.Role, &m.Text, &m.CreatedAt); err != nil {
			return nil, err
		}
		m.CreatedAt = m.CreatedAt.UTC()
		out = append(out, m)
	}
	return out, rows.Err()
}

func (s *MySQLChatStore) Create(ctx context.Context, userID uint64, role string, text string, createdAt *time.Time) (ChatMessage, error) {
	ts := time.Now().UTC()
	if createdAt != nil {
		ts = createdAt.UTC()
	}
	res, err := s.db.ExecContext(
		ctx,
		`INSERT INTO chat_messages(user_id, role, text, created_at) VALUES(?, ?, ?, ?)`,
		userID, role, text, ts,
	)
	if err != nil {
		return ChatMessage{}, err
	}
	id, err := res.LastInsertId()
	if err != nil {
		return ChatMessage{}, err
	}
	return ChatMessage{
		ID:        uint64(id),
		Role:      role,
		Text:      text,
		CreatedAt: ts,
	}, nil
}

func (s *MySQLChatStore) ClearByUser(ctx context.Context, userID uint64) error {
	_, err := s.db.ExecContext(ctx, `DELETE FROM chat_messages WHERE user_id=?`, userID)
	return err
}

// ===== Memory =====

type MemoryTaskStore struct {
	mu   sync.Mutex
	next uint64
	byU  map[uint64][]Task
}

func NewMemoryTaskStore() *MemoryTaskStore {
	return &MemoryTaskStore{
		next: 1,
		byU:  make(map[uint64][]Task),
	}
}

func (s *MemoryTaskStore) ListByUser(ctx context.Context, userID uint64) ([]Task, error) {
	_ = ctx
	s.mu.Lock()
	defer s.mu.Unlock()
	src := s.byU[userID]
	out := make([]Task, len(src))
	copy(out, src)
	return out, nil
}

func (s *MemoryTaskStore) Create(ctx context.Context, userID uint64, title string) (Task, error) {
	_ = ctx
	s.mu.Lock()
	defer s.mu.Unlock()
	now := time.Now().UTC()
	t := Task{
		ID:        s.next,
		Title:     title,
		IsDone:    false,
		CreatedAt: now,
		UpdatedAt: now,
	}
	s.next++
	s.byU[userID] = append(s.byU[userID], t)
	return t, nil
}

func (s *MemoryTaskStore) Update(ctx context.Context, userID uint64, id uint64, title *string, isDone *bool) (Task, error) {
	_ = ctx
	s.mu.Lock()
	defer s.mu.Unlock()
	arr := s.byU[userID]
	for i := range arr {
		if arr[i].ID != id {
			continue
		}
		if title != nil {
			arr[i].Title = *title
		}
		if isDone != nil {
			arr[i].IsDone = *isDone
			if *isDone {
				ts := time.Now().UTC()
				arr[i].DoneAt = &ts
			} else {
				arr[i].DoneAt = nil
			}
		}
		arr[i].UpdatedAt = time.Now().UTC()
		s.byU[userID] = arr
		return arr[i], nil
	}
	return Task{}, sql.ErrNoRows
}

func (s *MemoryTaskStore) Delete(ctx context.Context, userID uint64, id uint64) error {
	_ = ctx
	s.mu.Lock()
	defer s.mu.Unlock()
	arr := s.byU[userID]
	for i := range arr {
		if arr[i].ID != id {
			continue
		}
		s.byU[userID] = append(arr[:i], arr[i+1:]...)
		return nil
	}
	return sql.ErrNoRows
}

type MemoryChatStore struct {
	mu   sync.Mutex
	next uint64
	byU  map[uint64][]ChatMessage
}

func NewMemoryChatStore() *MemoryChatStore {
	return &MemoryChatStore{
		next: 1,
		byU:  make(map[uint64][]ChatMessage),
	}
}

func (s *MemoryChatStore) ListByUser(ctx context.Context, userID uint64, limit int) ([]ChatMessage, error) {
	_ = ctx
	s.mu.Lock()
	defer s.mu.Unlock()
	if limit <= 0 || limit > 500 {
		limit = 200
	}
	src := s.byU[userID]
	ordered := make([]ChatMessage, len(src))
	copy(ordered, src)
	sort.SliceStable(ordered, func(i, j int) bool {
		if ordered[i].CreatedAt.Equal(ordered[j].CreatedAt) {
			return ordered[i].ID < ordered[j].ID
		}
		return ordered[i].CreatedAt.Before(ordered[j].CreatedAt)
	})
	if len(ordered) > limit {
		ordered = ordered[len(ordered)-limit:]
	}
	out := make([]ChatMessage, len(ordered))
	copy(out, ordered)
	return out, nil
}

func (s *MemoryChatStore) Create(ctx context.Context, userID uint64, role string, text string, createdAt *time.Time) (ChatMessage, error) {
	_ = ctx
	s.mu.Lock()
	defer s.mu.Unlock()
	ts := time.Now().UTC()
	if createdAt != nil {
		ts = createdAt.UTC()
	}
	m := ChatMessage{
		ID:        s.next,
		Role:      role,
		Text:      text,
		CreatedAt: ts,
	}
	s.next++
	s.byU[userID] = append(s.byU[userID], m)
	return m, nil
}

func (s *MemoryChatStore) ClearByUser(ctx context.Context, userID uint64) error {
	_ = ctx
	s.mu.Lock()
	defer s.mu.Unlock()
	delete(s.byU, userID)
	return nil
}

func joinComma(items []string) string {
	if len(items) == 0 {
		return ""
	}
	out := items[0]
	for i := 1; i < len(items); i++ {
		out += ", " + items[i]
	}
	return out
}
