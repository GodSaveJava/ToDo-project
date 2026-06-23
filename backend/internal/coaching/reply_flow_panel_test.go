package coaching

import "testing"

func TestParseLLMConversationalReplyJSON(t *testing.T) {
	got := parseLLMConversationalReply(`{"message":"先歇会儿，我们再聊报告。","panelHint":"报告这几步，你看看顺不顺"}`)
	if got.Message != "先歇会儿，我们再聊报告。" {
		t.Fatalf("message = %q", got.Message)
	}
	if got.PanelHint != "报告这几步，你看看顺不顺" {
		t.Fatalf("panelHint = %q", got.PanelHint)
	}
}

func TestParseLLMConversationalReplyPlainTextFallback(t *testing.T) {
	got := parseLLMConversationalReply("先歇会儿，我们再聊报告。")
	if got.Message != "先歇会儿，我们再聊报告。" {
		t.Fatalf("message = %q", got.Message)
	}
	if got.PanelHint != "" {
		t.Fatalf("panelHint = %q, want empty", got.PanelHint)
	}
}

func TestBuildPanelHintFallback(t *testing.T) {
	got := buildPanelHintFallback(StagePlanReady, "写报告", false)
	if got == "" {
		t.Fatal("expected non-empty fallback")
	}
}
