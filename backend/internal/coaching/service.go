package coaching

import (
	"context"
	"encoding/json"
	"fmt"
	"sort"
	"strings"
	"time"

	"chatflow-backend/internal/data"
	"chatflow-backend/internal/store"
)

type Intensity string

const (
	IntensityGentle   Intensity = "gentle"
	IntensityBalanced Intensity = "balanced"
	IntensityFocused  Intensity = "focused"
)

type Profile struct {
	Tone             string    `json:"tone"`
	CoachingIntensity Intensity `json:"coachingIntensity"`
	NudgeFrequency   int       `json:"nudgeFrequency"`
}

type RuleType string

const (
	RuleSoftNudge         RuleType = "soft_nudge"
	RuleRecoverySuggestion RuleType = "recovery_suggestion"
)

type RuleDecision struct {
	Type    RuleType `json:"type"`
	Message string   `json:"message"`
}

type TaskSuggestion struct {
	Title string `json:"title"`
	Kind  string `json:"kind"`
}

type AnalyzeResult struct {
	Rule        *RuleDecision    `json:"rule,omitempty"`
	Suggestions []TaskSuggestion `json:"suggestions"`
}

type Service struct {
	kv    store.KV
	tasks data.TaskStore
}

func NewService(kv store.KV, tasks data.TaskStore) *Service {
	return &Service{kv: kv, tasks: tasks}
}

func (s *Service) LoadProfile(ctx context.Context, userID uint64) (Profile, error) {
	key := profileKey(userID)
	raw, err := s.kv.Get(ctx, key)
	if err != nil || strings.TrimSpace(raw) == "" {
		return defaultProfile(), nil
	}
	var p Profile
	if err := json.Unmarshal([]byte(raw), &p); err != nil {
		return defaultProfile(), nil
	}
	return sanitizeProfile(p), nil
}

func (s *Service) SaveProfile(ctx context.Context, userID uint64, p Profile) (Profile, error) {
	p = sanitizeProfile(p)
	b, err := json.Marshal(p)
	if err != nil {
		return Profile{}, err
	}
	if err := s.kv.Set(ctx, profileKey(userID), string(b), 0); err != nil {
		return Profile{}, err
	}
	return p, nil
}

func (s *Service) Analyze(ctx context.Context, userID uint64, input string, profile Profile) (AnalyzeResult, error) {
	text := strings.ToLower(strings.TrimSpace(input))
	profile = sanitizeProfile(profile)

	result := AnalyzeResult{
		Suggestions: classifySuggestions(extractSteps(input)),
	}
	if text == "" {
		return result, nil
	}

	if containsAny(text, []string{"不想", "拖延", "等会", "刷手机", "摆烂", "躺平"}) {
		shouldNudge, err := s.shouldEmitNudge(ctx, userID, profile.NudgeFrequency)
		if err != nil {
			return result, err
		}
		if !shouldNudge {
			return result, nil
		}
		result.Rule = &RuleDecision{
			Type:    RuleSoftNudge,
			Message: buildNudge(profile.CoachingIntensity),
		}
		return result, nil
	}
	if containsAny(text, []string{"崩溃", "太累", "做不动", "卡住"}) {
		result.Rule = &RuleDecision{
			Type:    RuleRecoverySuggestion,
			Message: buildRecovery(profile.CoachingIntensity),
		}
		return result, nil
	}
	return result, nil
}

func (s *Service) DoneSummary(ctx context.Context, userID uint64, when time.Time) (string, error) {
	items, err := s.tasks.ListByUser(ctx, userID)
	if err != nil {
		return "", err
	}
	lines := make([]string, 0, 6)
	for _, task := range items {
		if !task.IsDone || task.DoneAt == nil {
			continue
		}
		d := task.DoneAt.UTC()
		if d.Year() == when.UTC().Year() && d.Month() == when.UTC().Month() && d.Day() == when.UTC().Day() {
			lines = append(lines, task.Title)
		}
	}
	if len(lines) == 0 {
		return "今天先从一件最小的事开始，我们随时可以再回来推进。", nil
	}
	sort.Strings(lines)
	if len(lines) > 5 {
		lines = lines[:5]
	}
	return fmt.Sprintf("今天你完成了 %d 件事：\n• %s\n继续保持这个节奏就很好。", len(lines), strings.Join(lines, "\n• ")), nil
}

func profileKey(userID uint64) string { return fmt.Sprintf("coaching:profile:%d", userID) }
func nudgeCounterKey(userID uint64) string {
	return fmt.Sprintf("coaching:nudge_counter:%d", userID)
}

func defaultProfile() Profile {
	return Profile{Tone: "warm", CoachingIntensity: IntensityBalanced, NudgeFrequency: 2}
}

func sanitizeProfile(p Profile) Profile {
	if p.Tone == "" {
		p.Tone = "warm"
	}
	switch p.CoachingIntensity {
	case IntensityGentle, IntensityBalanced, IntensityFocused:
	default:
		p.CoachingIntensity = IntensityBalanced
	}
	if p.NudgeFrequency < 1 || p.NudgeFrequency > 5 {
		p.NudgeFrequency = 2
	}
	return p
}

func (s *Service) shouldEmitNudge(ctx context.Context, userID uint64, frequency int) (bool, error) {
	if frequency <= 1 {
		return true, nil
	}
	if userID == 0 {
		return true, nil
	}
	counter, err := s.kv.Incr(ctx, nudgeCounterKey(userID), 24*time.Hour)
	if err != nil {
		return false, err
	}
	return counter%int64(frequency) == 0, nil
}

func containsAny(text string, keywords []string) bool {
	for _, keyword := range keywords {
		if strings.Contains(text, keyword) {
			return true
		}
	}
	return false
}

func buildNudge(level Intensity) string {
	switch level {
	case IntensityGentle:
		return "我懂你现在有点想躲开，我们先做一个2分钟最小动作：把第一步标题写出来。做完再决定下一步。"
	case IntensityFocused:
		return "先别拉长战线：现在只做主线第一步 3 分钟。完成后你可以选择继续，或切换到一个恢复动作。"
	default:
		return "我理解你现在想回避。先给自己一个最小动作：只做第一步 3 分钟；如果还是难，我们切到替代动作。"
	}
}

func buildRecovery(level Intensity) string {
	switch level {
	case IntensityGentle:
		return "先别硬扛，我们做个恢复脚本：喝一口水，深呼吸三次，然后只做一个最小步骤。"
	case IntensityFocused:
		return "执行恢复脚本：60 秒呼吸 + 站起活动，然后回到主线第一步，限时 3 分钟。"
	default:
		return "先恢复一下：离开屏幕 60 秒，做三次慢呼吸，再回来只推进主线第一步。"
	}
}

func extractSteps(text string) []string {
	clean := strings.TrimSpace(text)
	if clean == "" {
		return nil
	}
	parts := strings.FieldsFunc(clean, func(r rune) bool {
		return r == '\n' || r == '。' || r == ';' || r == '；'
	})
	out := make([]string, 0, 6)
	for _, part := range parts {
		item := strings.TrimSpace(part)
		item = strings.TrimLeft(item, "1234567890.、- ")
		if item == "" {
			continue
		}
		out = append(out, item)
		if len(out) >= 8 {
			break
		}
	}
	return out
}

func classifySuggestions(steps []string) []TaskSuggestion {
	if len(steps) == 0 {
		return nil
	}
	results := make([]TaskSuggestion, 0, len(steps))
	results = append(results, TaskSuggestion{Title: steps[0], Kind: "mainline"})
	baitCount := 0
	for _, step := range steps[1:] {
		kind := "mainline"
		if containsAny(strings.ToLower(step), []string{"休息", "呼吸", "喝水", "恢复", "放松", "walk"}) {
			kind = "recovery"
		} else if baitCount < 2 {
			kind = "bait"
			baitCount++
		}
		results = append(results, TaskSuggestion{Title: step, Kind: kind})
	}
	return results
}
