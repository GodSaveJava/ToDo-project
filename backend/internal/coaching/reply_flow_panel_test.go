package coaching

import (
	"strings"
	"testing"
)

func TestParseLLMConversationalReplyJSON(t *testing.T) {
	got := parseLLMConversationalReply(`{"message":"message text","panelHint":"panel hint"}`)
	if got.Message != "message text" {
		t.Fatalf("message = %q", got.Message)
	}
	if got.PanelHint != "panel hint" {
		t.Fatalf("panelHint = %q", got.PanelHint)
	}
}

func TestParseLLMConversationalReplyPlainTextFallback(t *testing.T) {
	got := parseLLMConversationalReply("plain text")
	if got.Message != "plain text" {
		t.Fatalf("message = %q", got.Message)
	}
	if got.PanelHint != "" {
		t.Fatalf("panelHint = %q, want empty", got.PanelHint)
	}
}

func TestBuildPanelHintFallback(t *testing.T) {
	got := buildPanelHintFallback(StagePlanReady, "report", false)
	if got == "" {
		t.Fatal("expected non-empty fallback")
	}
}

func TestBuildPanelHintFallbackPlanLockedDoesNotSuggestPlan(t *testing.T) {
	got := buildPanelHintFallback(StageRefineOnly, "report", true)
	for _, forbidden := range []string{"plan", "join_plan"} {
		if strings.Contains(strings.ToLower(got), forbidden) {
			t.Fatalf("planLocked panel hint %q contains forbidden word %q", got, forbidden)
		}
	}
}
