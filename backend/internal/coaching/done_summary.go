package coaching

import (
	"fmt"
	"sort"
	"strings"
	"time"

	"chatflow-backend/internal/data"
)

func dailyCompletedTitles(items []data.Task, when time.Time) []string {
	today := when.UTC()
	lines := make([]string, 0, 6)
	for _, task := range items {
		if !task.IsDone || task.DoneAt == nil {
			continue
		}
		doneAt := task.DoneAt.UTC()
		if doneAt.Year() == today.Year() &&
			doneAt.Month() == today.Month() &&
			doneAt.Day() == today.Day() {
			lines = append(lines, task.Title)
		}
	}
	return lines
}

func buildDoneSummary(lines []string) string {
	if len(lines) == 0 {
		return "今天先从一件最小的事情开始，我们随时可以再回来推进。"
	}

	sort.Strings(lines)
	if len(lines) > 5 {
		lines = lines[:5]
	}
	return fmt.Sprintf(
		"今天你完成了 %d 件事：\n- %s\n继续保持这个节奏就很好。",
		len(lines),
		strings.Join(lines, "\n- "),
	)
}
