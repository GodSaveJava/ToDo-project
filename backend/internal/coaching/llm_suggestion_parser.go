package coaching

import (
	"encoding/json"
	"strings"
)

type llmAnalyzePayload struct {
	Suggestions []llmSuggestion `json:"suggestions"`
}

type llmSuggestion struct {
	Title string `json:"title"`
	Kind  string `json:"kind"`
}

func parseLLMSuggestions(raw string, input string) []TaskSuggestion {
	text := trimJSONFence(raw)
	if text == "" {
		return nil
	}

	var payload llmAnalyzePayload
	if err := json.Unmarshal([]byte(text), &payload); err != nil {
		return nil
	}
	return sanitizeSuggestions(payload.Suggestions, input)
}

func trimJSONFence(raw string) string {
	text := strings.TrimSpace(raw)
	if text == "" {
		return ""
	}
	text = strings.TrimPrefix(text, "```json")
	text = strings.TrimPrefix(text, "```")
	text = strings.TrimSuffix(text, "```")
	return strings.TrimSpace(text)
}
