package coaching

import (
	"context"
	"testing"
	"time"

	"chatflow-backend/internal/data"
	"chatflow-backend/internal/store"
)

func TestAnalyze_ClassifiesSuggestions(t *testing.T) {
	svc := NewService(store.NewMemory(), data.NewMemoryTaskStore())
	result := svc.Analyze("1. 写项目大纲\n2. 喝水休息一下\n3. 整理邮件", defaultProfile())
	if len(result.Suggestions) < 3 {
		t.Fatalf("expected >=3 suggestions, got %d", len(result.Suggestions))
	}
	if result.Suggestions[0].Kind != "mainline" {
		t.Fatalf("expected first kind mainline, got %s", result.Suggestions[0].Kind)
	}
}

func TestDoneSummary(t *testing.T) {
	taskStore := data.NewMemoryTaskStore()
	svc := NewService(store.NewMemory(), taskStore)
	ctx := context.Background()
	item, err := taskStore.Create(ctx, 1, "整理桌面")
	if err != nil {
		t.Fatal(err)
	}
	done := true
	_, err = taskStore.Update(ctx, 1, item.ID, nil, &done)
	if err != nil {
		t.Fatal(err)
	}
	summary, err := svc.DoneSummary(ctx, 1, time.Now().UTC())
	if err != nil {
		t.Fatal(err)
	}
	if summary == "" {
		t.Fatal("summary should not be empty")
	}
}
