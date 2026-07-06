package coaching

import (
	"strings"
	"testing"
)

func TestReplyStateRecognizesPlanLockPhrases(t *testing.T) {
	if !explicitlyReleasesPlanLock("add to plan") {
		t.Fatal("expected explicit release phrase to unlock plan lock")
	}
	if !prefersTalkingOnlyInput("just talk") {
		t.Fatal("expected talk-only phrase to be recognized")
	}
	if !prefersNoPlanYetInput("not ready to plan") {
		t.Fatal("expected no-plan-yet phrase to be recognized")
	}
	if !hasExplicitOrganizeInvite("please break this down") {
		t.Fatal("expected organize invite phrase to be recognized")
	}
}

func TestEnsureReplySuggestionsUsesFocusedDomainFallbacks(t *testing.T) {
	tests := []struct {
		name   string
		domain string
		want   string
	}{
		{name: "generic", domain: "", want: "Say the one thing you want to move"},
		{name: "report", domain: "report", want: "Open the document and write a temporary title"},
		{name: "ppt", domain: "ppt", want: "Open the PPT and write the first slide title"},
		{name: "email", domain: "email", want: "Open a draft and write the subject"},
		{name: "contact", domain: "contact", want: "Open the chat and write the first sentence"},
		{name: "organize", domain: "organize", want: "Pick one smallest area to organize"},
		{name: "resume", domain: "resume", want: "Open the resume and edit one heading"},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := ensureReplySuggestions(tt.domain, nil)
			if len(got) != 1 || got[0].Title != tt.want {
				t.Fatalf("ensureReplySuggestions(%q) = %#v, want title %q", tt.domain, got, tt.want)
			}
		})
	}
}

func TestFormatReplyMessageKeepsStructure(t *testing.T) {
	reply := &AnalyzeReply{
		Receive: "Got it.",
		Goal:    "Contact teacher",
		Suggestions: []TaskSuggestion{
			{Title: "Write the first sentence", Kind: "mainline"},
			{Title: "Send the question", Kind: "bait"},
		},
		Question: "Start with which step?",
	}

	got := formatReplyMessage(reply, "warm")
	for _, want := range []string{
		"Got it.",
		"I'll keep us focused on: Contact teacher.",
		"Start with these steps:",
		"1. Write the first sentence",
		"2. Send the question",
		"Start with which step?",
	} {
		if !strings.Contains(got, want) {
			t.Fatalf("expected formatted message to contain %q, got %q", want, got)
		}
	}
}
