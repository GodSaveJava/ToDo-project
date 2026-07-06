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
		return "Start with one tiny thing today. We can come back anytime."
	}

	sort.Strings(lines)
	if len(lines) > 5 {
		lines = lines[:5]
	}
	return fmt.Sprintf(
		"Today you completed %d item(s):\n- %s\nKeep this rhythm.",
		len(lines),
		strings.Join(lines, "\n- "),
	)
}
