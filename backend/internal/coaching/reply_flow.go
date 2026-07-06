package coaching

import (
	"context"
	"encoding/json"
	"fmt"
	"strings"

	"chatflow-backend/internal/llm"
)

func buildConversationalReply(
	input string,
	suggestions []TaskSuggestion,
	rule *RuleDecision,
	planLocked bool,
	tone string,
	focusDomain string,
) *AnalyzeReply {
	replySuggestions := ensureReplySuggestions(focusDomain, suggestions)
	if len(replySuggestions) == 0 && rule == nil {
		return nil
	}

	reply := &AnalyzeReply{
		Receive:     buildReceiveSentence(input, rule, tone),
		Goal:        inferCurrentGoal(input, replySuggestions),
		Question:    buildReplyQuestionForInput(input, len(replySuggestions) > 0, planLocked, tone),
		Suggestions: replySuggestions,
	}
	reply.Message = formatReplyMessage(reply, tone)
	return reply
}

func (s *Service) analyzeSuggestionsWithLLM(ctx context.Context, input string) ([]TaskSuggestion, error) {
	reply, err := s.llm.Chat(ctx, llm.ChatRequest{
		Temperature: 0.2,
		Messages: []llm.Message{
			{Role: "system", Content: coachingAnalyzeSystemPrompt},
			{Role: "user", Content: strings.TrimSpace(input)},
		},
	})
	if err != nil {
		return nil, nil
	}
	return parseLLMSuggestions(reply.Reply, input), nil
}

const coachingAnalyzeSystemPrompt = `You are an ADHD-friendly task coach.
Convert informal user input into structured suggestions for a coaching panel.

Rules:
1. Capture the real goal without echoing the full user sentence.
2. Return 2 to 5 suggestions. The first suggestion must be kind "mainline".
3. A mainline is a concrete next action, not an oversized outcome like "finish the whole report".
4. Use kind "bait" only for tiny starter actions that take 30 seconds to 3 minutes.
5. Use kind "recovery" only when the user is clearly exhausted, stuck, or overwhelmed.
6. Titles must be short, actionable, and task-like.
7. Output JSON only, no markdown or explanation.

Schema: {"suggestions":[{"title":"...","kind":"mainline|bait|recovery"}]}`

const coachingReplySystemPrompt = `You are a warm ADHD-friendly coaching companion.
You receive the user's current message, recent chat history, and background suggestions.

Reply rules:
- Respond to the specific user context, without generic openings.
- Use the user's language when possible.
- Keep the message concise.
- Return JSON only: {"message":"...","panelHint":"..."}.
- panelHint must be a short confirmation-panel title.
- If the user is not ready to plan, do not suggest adding or locking a plan.`

type conversationalReplyResult struct {
	Message   string
	PanelHint string
}

type llmConversationalPayload struct {
	Message   string `json:"message"`
	PanelHint string `json:"panelHint"`
}

func (s *Service) buildLLMConversationalReply(
	ctx context.Context,
	input string,
	suggestions []TaskSuggestion,
	history []HistoryMessage,
	tone string,
) (conversationalReplyResult, error) {
	messages := make([]llm.Message, 0, len(history)+3)
	messages = append(messages, llm.Message{Role: "system", Content: coachingReplySystemPrompt})

	for _, h := range history {
		messages = append(messages, llm.Message{Role: h.Role, Content: h.Content})
	}

	if len(suggestions) > 0 {
		messages = append(messages, llm.Message{
			Role:    "system",
			Content: "Background suggestions: " + formatSuggestionsForContext(suggestions),
		})
	}

	toneHints := map[string]string{
		"calm":     "Tone hint: calm and concise.",
		"humorous": "Tone hint: light and gently humorous.",
		"warm":     "Tone hint: warm and kind.",
	}
	if hint, ok := toneHints[tone]; ok {
		messages = append(messages, llm.Message{Role: "system", Content: hint})
	}

	messages = append(messages, llm.Message{Role: "user", Content: strings.TrimSpace(input)})

	resp, err := s.llm.Chat(ctx, llm.ChatRequest{
		Temperature: 0.7,
		Messages:    messages,
	})
	if err != nil {
		return conversationalReplyResult{}, nil
	}
	return parseLLMConversationalReply(resp.Reply), nil
}

func parseLLMConversationalReply(raw string) conversationalReplyResult {
	text := trimJSONFence(raw)
	if text == "" {
		return conversationalReplyResult{}
	}

	var payload llmConversationalPayload
	if err := json.Unmarshal([]byte(text), &payload); err != nil {
		trimmed := strings.TrimSpace(raw)
		if trimmed == "" {
			return conversationalReplyResult{}
		}
		return conversationalReplyResult{Message: trimmed}
	}

	return conversationalReplyResult{
		Message:   strings.TrimSpace(payload.Message),
		PanelHint: strings.TrimSpace(payload.PanelHint),
	}
}

func buildPanelHintFallback(stage AnalyzeStage, goal string, planLocked bool) string {
	if planLocked {
		return "Keep refining"
	}
	switch stage {
	case StagePlanReady:
		return "Ready to organize steps"
	case StageSoftRefineWithJoinAvailable:
		return "Review these steps"
	case StageRefineOnly:
		return "Keep refining steps"
	default:
		if strings.TrimSpace(goal) != "" {
			return fmt.Sprintf("Refine %q first", strings.TrimSpace(goal))
		}
		return "Keep refining steps"
	}
}

func formatSuggestionsForContext(suggestions []TaskSuggestion) string {
	parts := make([]string, 0, len(suggestions))
	for i, s := range suggestions {
		parts = append(parts, fmt.Sprintf("%d.%s(%s)", i+1, s.Title, s.Kind))
	}
	return strings.Join(parts, ", ")
}
