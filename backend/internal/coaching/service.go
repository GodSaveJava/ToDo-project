package coaching

import (
	"context"
	"encoding/json"
	"strings"
	"time"

	"chatflow-backend/internal/data"
	"chatflow-backend/internal/llm"
	"chatflow-backend/internal/store"
)

type Intensity string

const (
	IntensityGentle   Intensity = "gentle"
	IntensityBalanced Intensity = "balanced"
	IntensityFocused  Intensity = "focused"
)

type Profile struct {
	Tone              string    `json:"tone"`
	CoachingIntensity Intensity `json:"coachingIntensity"`
	NudgeFrequency    int       `json:"nudgeFrequency"`
}

type RuleType string

const (
	RuleSoftNudge          RuleType = "soft_nudge"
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

type ReplyAction string

const (
	ActionJoinPlan    ReplyAction = "join_plan"
	ActionMakeLighter ReplyAction = "make_lighter"
	ActionWrongGoal   ReplyAction = "wrong_goal"
	ActionKeepTalking ReplyAction = "keep_talking"
)

type AnalyzeStage string

const (
	StageRefineOnly                  AnalyzeStage = "refine_only"
	StageSoftRefineWithJoinAvailable AnalyzeStage = "soft_refine_with_join_available"
	StagePlanReady                   AnalyzeStage = "plan_ready"
)

type AnalyzeReply struct {
	Message     string           `json:"message"`
	PanelHint   string           `json:"panelHint,omitempty"`
	Receive     string           `json:"receive,omitempty"`
	Goal        string           `json:"goal,omitempty"`
	Question    string           `json:"question,omitempty"`
	Suggestions []TaskSuggestion `json:"suggestions,omitempty"`
}

type AnalyzeResult struct {
	Rule        *RuleDecision    `json:"rule,omitempty"`
	Reply       *AnalyzeReply    `json:"reply,omitempty"`
	Actions     []ReplyAction    `json:"actions,omitempty"`
	Stage       AnalyzeStage     `json:"stage,omitempty"`
	FocusDomain string           `json:"focusDomain,omitempty"`
	FocusGoal   string           `json:"focusGoal,omitempty"`
	PlanLocked  bool             `json:"planLocked,omitempty"`
	Suggestions []TaskSuggestion `json:"suggestions"`
}

// HistoryMessage is a single turn from the conversation, passed in by the client
// so the LLM can produce a contextually-aware reply.
type HistoryMessage struct {
	Role    string
	Content string
}

type AnalyzeContext struct {
	PlanLocked bool
	History    []HistoryMessage
}

type suggestionContext struct {
	Domain string
}

type Service struct {
	kv    store.KV
	tasks data.TaskStore
	llm   *llm.Service
}

func NewService(kv store.KV, tasks data.TaskStore, llmService *llm.Service) *Service {
	return &Service{kv: kv, tasks: tasks, llm: llmService}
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

func (s *Service) Analyze(
	ctx context.Context,
	userID uint64,
	input string,
	profile Profile,
	analyzeCtx ...AnalyzeContext,
) (AnalyzeResult, error) {
	text := strings.ToLower(strings.TrimSpace(input))
	profile = sanitizeProfile(profile)

	var resolvedCtx AnalyzeContext
	if len(analyzeCtx) > 0 {
		resolvedCtx = analyzeCtx[0]
	}

	suggestions, err := s.analyzeSuggestions(ctx, input)
	if err != nil {
		return AnalyzeResult{}, err
	}

	result := AnalyzeResult{Suggestions: suggestions}
	if text == "" {
		return result, nil
	}

	planLocked := resolvePlanLocked(input, resolvedCtx)
	result.PlanLocked = planLocked
	result.Stage = resolveAnalyzeStage(input, planLocked)

	if containsAny(text, avoidanceKeywords()) {
		shouldNudge, err := s.shouldEmitNudge(ctx, userID, profile.NudgeFrequency)
		if err != nil {
			return result, err
		}
		if !shouldNudge {
			result = s.finalizeWithLLMReply(ctx, result, input, suggestions, nil, planLocked, profile, resolvedCtx.History)
			return result, nil
		}
		result.Rule = &RuleDecision{
			Type:    RuleSoftNudge,
			Message: buildNudge(profile.CoachingIntensity),
		}
	}

	if containsAny(text, recoveryKeywords()) {
		result.Rule = &RuleDecision{
			Type:    RuleRecoverySuggestion,
			Message: buildRecovery(profile.CoachingIntensity),
		}
	}

	result = s.finalizeWithLLMReply(ctx, result, input, suggestions, result.Rule, planLocked, profile, resolvedCtx.History)

	return result, nil
}

// finalizeWithLLMReply attempts to build the conversational reply using the LLM
// (second call), falling back to template assembly when the LLM is unavailable.
func (s *Service) finalizeWithLLMReply(
	ctx context.Context,
	result AnalyzeResult,
	input string,
	suggestions []TaskSuggestion,
	rule *RuleDecision,
	planLocked bool,
	profile Profile,
	history []HistoryMessage,
) AnalyzeResult {
	result = finalizeAnalyzeResult(result, input, suggestions, rule, planLocked, profile.Tone)

	if s.llm != nil {
		llmReply, _ := s.buildLLMConversationalReply(ctx, input, suggestions, history, profile.Tone)
		if result.Reply == nil {
			result.Reply = &AnalyzeReply{}
		}
		if llmReply.Message != "" && !planLocked {
			result.Reply.Message = llmReply.Message
		}
		if llmReply.PanelHint != "" && !planLocked {
			result.Reply.PanelHint = llmReply.PanelHint
		}
	}

	if result.Reply != nil && planLocked {
		result.Reply.PanelHint = buildPanelHintFallback(result.Stage, result.FocusGoal, planLocked)
	}
	if result.Reply != nil && strings.TrimSpace(result.Reply.PanelHint) == "" {
		result.Reply.PanelHint = buildPanelHintFallback(result.Stage, result.FocusGoal, planLocked)
	}

	return result
}

func finalizeAnalyzeResult(
	result AnalyzeResult,
	input string,
	suggestions []TaskSuggestion,
	rule *RuleDecision,
	planLocked bool,
	tone string,
) AnalyzeResult {
	provisionalGoal := resolveFinalFocusGoal(input, suggestions, nil)
	provisionalDomain := resolveTaskDomain(input, provisionalGoal)
	result.Reply = buildConversationalReply(input, suggestions, rule, planLocked, tone, provisionalDomain)
	result.Actions = buildReplyActions(result.Stage)
	result.FocusGoal = resolveFinalFocusGoal(input, suggestions, result.Reply)
	result.FocusDomain = resolveTaskDomain(input, result.FocusGoal)
	return result
}

func (s *Service) analyzeSuggestions(ctx context.Context, input string) ([]TaskSuggestion, error) {
	if strings.TrimSpace(input) == "" {
		return nil, nil
	}
	if s.llm != nil {
		suggestions, err := s.analyzeSuggestionsWithLLM(ctx, input)
		if err != nil {
			return nil, err
		}
		if len(suggestions) > 0 {
			return suggestions, nil
		}
	}
	return classifySuggestions(extractSteps(input), input), nil
}

func (s *Service) DoneSummary(ctx context.Context, userID uint64, when time.Time) (string, error) {
	items, err := s.tasks.ListByUser(ctx, userID)
	if err != nil {
		return "", err
	}
	return buildDoneSummary(dailyCompletedTitles(items, when)), nil
}

func (s *Service) shouldEmitNudge(ctx context.Context, userID uint64, frequency int) (bool, error) {
	if frequency <= 1 || userID == 0 {
		return true, nil
	}
	counter, err := s.kv.Incr(ctx, nudgeCounterKey(userID), 24*time.Hour)
	if err != nil {
		return false, err
	}
	return counter%int64(frequency) == 0, nil
}
