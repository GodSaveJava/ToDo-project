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

const coachingAnalyzeSystemPrompt = "你是一个 ADHD 友好的任务教练。你要把用户的口语化输入转成结构化建议，用于支持对话式教练与计划确认面板。\n\n" +
	"请遵守以下规则：\n" +
	"1. 先抓住用户真正想推进的主目标，不要复述用户原话。\n" +
	"2. 输出 2 到 5 条建议，其中第一条必须是 mainline。\n" +
	"3. mainline 是真正推进主目标的可执行下一步，不能是\u201c完成整份报告\u201d这类过大的结果型任务。\n" +
	"4. 只在任务明显复杂、难以开始时，才可以输出 0 到 2 条 bait。\n" +
	"5. bait 必须紧扣用户当前场景自己写，能在 30 秒到 3 分钟内完成，目的是帮助启动；要写用户正在做的那件事的「极小第一步」，不能套模板（如泛泛的「打开文档写标题」），不能是无关小事，也不能是奖励或休息伪装成的任务。示例：作业多→「先看数学作业第一题」；写报告→「先给报告起一个临时标题」；回邮件→「先写一句老师您好」。\n" +
	"6. 只在用户明显累了、崩了、完全做不动时，才可以输出 0 到 1 条 recovery。\n" +
	"7. title 必须是短句、可直接执行、像待办事项，不能是空话、鸡汤或纯情绪表达。\n" +
	"8. 不要输出 markdown，不要解释，只输出 JSON。\n\n" +
	"最终只能输出：{\"suggestions\":[{\"title\":\"...\",\"kind\":\"mainline|bait|recovery\"}]}"

// coachingReplySystemPrompt drives the second LLM call whose sole purpose is
// producing the conversational message shown to the user. Unlike the first call
// (which extracts structured suggestions at temperature 0.2), this call runs at
// a higher temperature so the reply feels natural and contextually specific.
const coachingReplySystemPrompt = `你是一个 ADHD 友好的陪伴教练，风格温暖、自然，像可靠朋友。

你会收到：用户当前说的话、最近几轮对话记录（如有）、以及已梳理出的建议步骤作为背景参考。

回复原则：
- 针对用户具体说的内容来回应，不说套话（"我先帮你"、"我理解"、"收到"这类开场白要避免）
- 自己判断是否需要分条，不强制列表，对话感优先
- 如果用户在倾诉情绪，先回应情绪，再引向行动
- 如果要收尾，用一句自然的问句，不要每次都问同样结构的问题
- 回复 80 字以内，中文，短句
- 同时输出 panelHint：建议确认面板的简短标题（15 字以内），要针对当前情境、口语自然，避免套话（如「我先帮你」「理出了几步」）
- 不要输出 markdown，只输出 JSON：{"message":"...","panelHint":"..."}`

type conversationalReplyResult struct {
	Message   string
	PanelHint string
}

type llmConversationalPayload struct {
	Message   string `json:"message"`
	PanelHint string `json:"panelHint"`
}

// buildLLMConversationalReply makes a second LLM call to generate a natural,
// context-aware conversational reply. It injects conversation history and the
// already-extracted suggestions as background context.
//
// Returns empty fields on any error so the caller can fall back gracefully.
func (s *Service) buildLLMConversationalReply(
	ctx context.Context,
	input string,
	suggestions []TaskSuggestion,
	history []HistoryMessage,
	tone string,
) (conversationalReplyResult, error) {
	messages := make([]llm.Message, 0, len(history)+3)
	messages = append(messages, llm.Message{Role: "system", Content: coachingReplySystemPrompt})

	// Inject conversation history so the LLM can maintain coherence across turns.
	for _, h := range history {
		messages = append(messages, llm.Message{Role: h.Role, Content: h.Content})
	}

	// Provide the structured suggestions as silent background context.
	if len(suggestions) > 0 {
		messages = append(messages, llm.Message{
			Role:    "system",
			Content: "（背景参考 — 已梳理建议：" + formatSuggestionsForContext(suggestions) + "）",
		})
	}

	// Tone hint so the model can calibrate style.
	toneHints := map[string]string{
		"calm":     "（风格提示：偏冷静简洁）",
		"humorous": "（风格提示：可以轻松幽默）",
		"warm":     "（风格提示：温暖亲切）",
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
		// Backward-compatible: treat the whole response as the message.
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
		return "这几步可以先定下来，你看看要不要收进计划。"
	}
	switch stage {
	case StagePlanReady:
		return "步骤挺清楚了，要不要整理进计划？"
	case StageSoftRefineWithJoinAvailable:
		return "我收成这样了，你看看对不对。"
	case StageRefineOnly:
		return "先顺着这几步聊聊，看哪里要改。"
	default:
		if strings.TrimSpace(goal) != "" {
			return fmt.Sprintf("关于「%s」，我们先顺一顺。", strings.TrimSpace(goal))
		}
		return "先顺着这几步聊聊，看哪里要改。"
	}
}

// formatSuggestionsForContext serialises suggestions into a compact human-readable
// string suitable for injection into a system prompt.
func formatSuggestionsForContext(suggestions []TaskSuggestion) string {
	parts := make([]string, 0, len(suggestions))
	for i, s := range suggestions {
		parts = append(parts, fmt.Sprintf("%d.%s(%s)", i+1, s.Title, s.Kind))
	}
	return strings.Join(parts, "、")
}
