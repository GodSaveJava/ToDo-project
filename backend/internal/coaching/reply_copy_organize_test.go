package coaching

import (
	"strings"
	"testing"
)

func TestBuildReplyQuestionForInputUsesOrganizeInviteVariants(t *testing.T) {
	gotNoSuggestions := buildReplyQuestionForInput("please break this down", false, false, "warm")
	if !containsAny(gotNoSuggestions, []string{
		"split this into two or three steps",
		"break it down first",
	}) {
		t.Fatalf("unexpected organize-invite question without suggestions: %q", gotNoSuggestions)
	}

	gotWithSuggestions := buildReplyQuestionForInput("please break this down", true, false, "warm")
	if !containsAny(gotWithSuggestions, []string{
		"We have steps now",
		"make the first step smaller",
	}) {
		t.Fatalf("unexpected organize-invite question with suggestions: %q", gotWithSuggestions)
	}

	if strings.Contains(strings.ToLower(gotNoSuggestions), "add this to the plan") ||
		strings.Contains(strings.ToLower(gotWithSuggestions), "add this to the plan") {
		t.Fatalf("expected organize invite questions to stay in refine wording, got %q / %q", gotNoSuggestions, gotWithSuggestions)
	}
}
