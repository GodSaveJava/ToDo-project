// Package-level note: all functions in this file are FALLBACK-ONLY.
// They are called only when the LLM-based conversational reply
// (buildLLMConversationalReply in reply_flow.go) is unavailable or returns
// an empty string.
package coaching

import (
	"fmt"
	"hash/fnv"
	"strings"
)

func pickReplyVariant(seed string, variants ...string) string {
	if len(variants) == 0 {
		return ""
	}
	if len(variants) == 1 {
		return variants[0]
	}
	h := fnv.New32a()
	_, _ = h.Write([]byte(seed))
	return variants[int(h.Sum32())%len(variants)]
}

func ensureReplySuggestions(focusDomain string, suggestions []TaskSuggestion) []TaskSuggestion {
	if len(suggestions) > 0 {
		return suggestions
	}

	title := "Say the one thing you want to move"
	switch focusDomain {
	case "report":
		title = "Open the document and write a temporary title"
	case "ppt":
		title = "Open the PPT and write the first slide title"
	case "email":
		title = "Open a draft and write the subject"
	case "contact":
		title = "Open the chat and write the first sentence"
	case "organize":
		title = "Pick one smallest area to organize"
	case "resume":
		title = "Open the resume and edit one heading"
	}

	return []TaskSuggestion{{Title: title, Kind: "mainline"}}
}

func inferCurrentGoal(input string, suggestions []TaskSuggestion) string {
	for _, item := range suggestions {
		if item.Kind == "recovery" {
			continue
		}
		title := strings.TrimSpace(item.Title)
		if title != "" {
			return title
		}
	}
	if normalized := refineMainlineTitle(normalizeSuggestionTitle(input), input); normalized != "" {
		return normalized
	}
	return "Start this thing"
}

func buildReceiveSentence(input string, rule *RuleDecision, tone string) string {
	if rule != nil {
		switch rule.Type {
		case RuleRecoverySuggestion:
			switch tone {
			case "calm":
				return "Pause first and let your nervous system settle."
			case "humorous":
				return "Let's recharge before touching the next step."
			default:
				return "This sounds heavy. Let's stop pushing for a moment."
			}
		case RuleSoftNudge:
			switch tone {
			case "calm":
				return "Avoiding it makes sense. Let's make the action tiny."
			case "humorous":
				return "The escape route is visible. Let's make this a two-minute action."
			default:
				return "I can hear the urge to avoid it. Let's make the first move lighter."
			}
		}
	}

	lower := strings.ToLower(strings.TrimSpace(input))
	switch {
	case containsAny(lower, []string{"tired", "overwhelmed", "stuck", "\u7d2f", "\u4e71", "\u5d29\u6e83"}):
		return "This feels a bit heavy, so let's make it lighter."
	case containsAny(lower, []string{"where to start", "how to start", "don't know", "\u4e0d\u77e5\u9053", "\u600e\u4e48\u5f00\u59cb"}):
		return "The first step is still fuzzy. Let's make it clearer."
	default:
		seed := tone + "|" + input + "|none"
		switch tone {
		case "calm":
			return pickReplyVariant(seed,
				"Got it. I'll slow this down and find a lighter starting point.",
				"Got it. I'll organize this into an easier first move.")
		case "humorous":
			return pickReplyVariant(seed,
				"Got it. Let's untangle this into one doable entry point.",
				"Got it. We'll find the smallest place to start.")
		default:
			return pickReplyVariant(seed,
				"I'll gather this into something easier to start.",
				"I'll help make this lighter and find one small starting point.",
				"I'll keep attention on the easiest next move.")
		}
	}
}

func buildReplyQuestion(hasSuggestions bool, tone string) string {
	if !hasSuggestions {
		return pickReplyVariant(tone+"|nosugg|question",
			"Do you want to name the main thing first, or should I keep helping you sort it?",
			"Should we clarify the current state before choosing what moves first?")
	}
	switch tone {
	case "calm":
		return pickReplyVariant("calm|sugg|question",
			"Add this to the plan, or make the first step even lighter?",
			"Put it in the plan now, or shrink it a little more?")
	case "humorous":
		return pickReplyVariant("humorous|sugg|question",
			"Plan it now, or lower the difficulty one more notch?",
			"This can enter the plan, or we can shrink the first step.")
	default:
		return pickReplyVariant("warm|sugg|question",
			"Should I organize these steps into the plan? If it still feels heavy, we can shrink them.",
			"Should we gently put these steps into the plan, then decide whether to shrink more?")
	}
}

func buildReplyQuestionForInput(input string, hasSuggestions bool, planLocked bool, tone string) string {
	if planLocked {
		if !hasSuggestions {
			return pickReplyVariant(tone+"|planlocked|nosugg|input",
				"You can keep talking. I will help sort it first. Which part feels most present?",
				"No plan yet. We will only record and refine. What feels most stuck?")
		}
		return pickReplyVariant(tone+"|planlocked|sugg|input",
			"No rush to decide. Let's keep refining it. Which part feels most stuck?",
			"No plan yet. Let's keep making it clearer. What is the tightest part?")
	}
	if prefersRefineBeforePlanInput(input) {
		if hasMixedTaskDomainsWithoutPriority(input) {
			return pickReplyVariant(tone+"|mixed|refine|input",
				"There are several tasks. Should we pick the first one, then shrink it?",
				"Let's choose one priority first, then make the first step lighter.")
		}
		return pickReplyVariant(tone+"|refine|input",
			"Should we sort the messiest part first, then find the easiest first step?",
			"Can we shrink the current blocker before turning it into a plan?")
	}
	if hasExplicitOrganizeInvite(input) {
		if !hasSuggestions {
			return pickReplyVariant(tone+"|organize|nosugg|input",
				"Should I split this into two or three steps and find the easiest one?",
				"Should we break it down first, then pick the easiest part?")
		}
		return pickReplyVariant(tone+"|organize|sugg|input",
			"We have steps now. Keep simplifying, or follow this route first?",
			"Should we make the first step smaller?")
	}
	return buildReplyQuestion(hasSuggestions, tone)
}

func formatReplyMessage(reply *AnalyzeReply, tone string) string {
	if reply == nil {
		return ""
	}

	parts := make([]string, 0, 4)
	if strings.TrimSpace(reply.Receive) != "" {
		parts = append(parts, strings.TrimSpace(reply.Receive))
	}
	if strings.TrimSpace(reply.Goal) != "" {
		switch tone {
		case "calm":
			parts = append(parts, fmt.Sprintf("Current focus: %s.", reply.Goal))
		case "humorous":
			parts = append(parts, fmt.Sprintf("Let's lock onto this: %s.", reply.Goal))
		default:
			parts = append(parts, fmt.Sprintf("I'll keep us focused on: %s.", reply.Goal))
		}
	}
	if len(reply.Suggestions) > 0 {
		header := "Start with these steps:"
		switch tone {
		case "calm":
			header = "Low-friction starting moves:"
		case "humorous":
			header = "Suggested order:"
		}
		lines := []string{header}
		for index, item := range reply.Suggestions {
			title := strings.TrimSpace(item.Title)
			if title == "" {
				continue
			}
			lines = append(lines, fmt.Sprintf("%d. %s", index+1, title))
			if len(lines) >= 4 {
				break
			}
		}
		parts = append(parts, strings.Join(lines, "\n"))
	}
	if strings.TrimSpace(reply.Question) != "" {
		parts = append(parts, strings.TrimSpace(reply.Question))
	}
	return strings.Join(parts, "\n\n")
}
