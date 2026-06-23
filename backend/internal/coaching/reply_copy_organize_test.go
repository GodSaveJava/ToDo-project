package coaching

import "testing"

func TestBuildReplyQuestionForInputUsesOrganizeInviteVariants(t *testing.T) {
	gotNoSuggestions := buildReplyQuestionForInput("你先帮我理成两三步看看", false, false, "warm")
	if !containsAny(gotNoSuggestions, []string{
		"要不我先帮你把它理成两三步，看看哪一步最容易先动？",
		"要不我先帮你把它理成几步，先找最容易动的那一块？",
		"要不我先帮你把它理成三小步，先找最容易动的那一步？",
	}) {
		t.Fatalf("unexpected organize-invite question without suggestions: %q", gotNoSuggestions)
	}

	gotWithSuggestions := buildReplyQuestionForInput("你先帮我理成两三步看看", true, false, "warm")
	if !containsAny(gotWithSuggestions, []string{
		"要不我先帮你把它收成两三步，或者再帮你把第一步缩小一点？",
		"要不我先帮你把它整理成几步，再看看第一步能不能更轻？",
	}) {
		t.Fatalf("unexpected organize-invite question with suggestions: %q", gotWithSuggestions)
	}

	if containsAny(gotNoSuggestions, []string{"加入计划", "整理进计划"}) || containsAny(gotWithSuggestions, []string{"加入计划", "整理进计划"}) {
		t.Fatalf("expected organize invite questions to stay in refine/soft-refine wording, got %q / %q", gotNoSuggestions, gotWithSuggestions)
	}
}

func TestBuildReplyQuestionForInputUsesThirdWarmOrganizeVariant(t *testing.T) {
	got := buildReplyQuestionForInput("你先帮我理成两三步看看", false, false, "warm")
	if got != "要不我先帮你把它理成三小步，先找最容易动的那一步？" {
		t.Fatalf("unexpected third warm organize variant: %q", got)
	}
}
