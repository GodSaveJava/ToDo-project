package coaching

import "testing"

func TestReplyStateRecognizesReadableChinesePhrases(t *testing.T) {
	if !explicitlyReleasesPlanLock("\u53ef\u4ee5\u52a0\u5165\u8ba1\u5212") {
		t.Fatal("expected explicit release phrase to unlock plan lock")
	}
	if !prefersTalkingOnlyInput("\u5148\u522b\u7ed9\u6211\u8ba1\u5212\uff0c\u6211\u53ea\u662f\u60f3\u8bf4\u4e00\u8bf4") {
		t.Fatal("expected talk-only phrase to be recognized")
	}
	if !prefersNoPlanYetInput("\u4e0d\u7528\u73b0\u5728\u52a0\u5230\u8ba1\u5212") {
		t.Fatal("expected no-plan-yet phrase to be recognized")
	}
	if !hasExplicitOrganizeInvite("\u4f60\u5148\u5e2e\u6211\u7406\u6210\u4e24\u4e09\u6b65\u770b\u770b") {
		t.Fatal("expected organize invite phrase to be recognized")
	}
}

func TestEnsureReplySuggestionsUsesFocusedDomainFallbacks(t *testing.T) {
	tests := []struct {
		name   string
		domain string
		want   string
	}{
		{name: "generic", domain: "", want: "\u5148\u8bf4\u8bf4\u73b0\u5728\u6700\u60f3\u63a8\u8fdb\u7684\u90a3\u4e00\u4ef6\u4e8b"},
		{name: "report", domain: "report", want: "\u6253\u5f00\u6587\u6863\uff0c\u5148\u5199\u6807\u9898"},
		{name: "ppt", domain: "ppt", want: "\u6253\u5f00PPT\uff0c\u5148\u5199\u9996\u9875\u6807\u9898"},
		{name: "email", domain: "email", want: "\u6253\u5f00\u8349\u7a3f\uff0c\u5148\u5199\u4e3b\u9898"},
		{name: "contact", domain: "contact", want: "\u6253\u5f00\u5bf9\u8bdd\u6846\uff0c\u5148\u5199\u7b2c\u4e00\u53e5"},
		{name: "organize", domain: "organize", want: "\u5148\u6574\u7406\u51fa\u4e00\u4e2a\u6700\u5c0f\u533a\u5757"},
		{name: "resume", domain: "resume", want: "\u6253\u5f00\u7b80\u5386\uff0c\u5148\u6539\u6807\u9898"},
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

func TestEnsureReplySuggestionsPrefersFocusedDomainOverBackgroundKeywords(t *testing.T) {
	got := ensureReplySuggestions("contact", nil)
	if len(got) != 1 {
		t.Fatalf("expected one fallback suggestion, got %#v", got)
	}
	if got[0].Title != "\u6253\u5f00\u5bf9\u8bdd\u6846\uff0c\u5148\u5199\u7b2c\u4e00\u53e5" {
		t.Fatalf("expected contact fallback to win over any background report wording, got %#v", got)
	}
}

func TestToneSpecificReplyCopyUsesReadableChinese(t *testing.T) {
	reply := &AnalyzeReply{
		Receive: "\u6536\u5230\u3002",
		Goal:    "\u8054\u7cfb\u8001\u5e08\u95ee\u6e05\u695a\u8981\u6c42",
		Suggestions: []TaskSuggestion{
			{Title: "\u6253\u5f00\u5bf9\u8bdd\u6846\u5199\u7b2c\u4e00\u53e5", Kind: "mainline"},
		},
		Question: "\u8981\u7ee7\u7eed\u7f29\u5c0f\u4e00\u70b9\uff0c\u8fd8\u662f\u5148\u6309\u8fd9\u4e00\u6b65\u5f00\u59cb\uff1f",
	}

	if got := buildReceiveSentence("\u6211\u73b0\u5728\u5f88\u4e71", nil, "warm"); !containsAny(got, []string{
		"\u6211\u5148\u5e2e\u4f60\u628a\u8fd9\u6bb5\u8bdd\u6536\u4e00\u6536\uff0c\u770b\u770b\u600e\u4e48\u66f4\u5bb9\u6613\u5f00\u59cb\u3002",
		"\u6211\u5148\u966a\u4f60\u628a\u8fd9\u4ef6\u4e8b\u62c6\u8f7b\u4e00\u70b9\uff0c\u770b\u770b\u80fd\u4e0d\u80fd\u4ece\u4e00\u4e2a\u5c0f\u8d77\u70b9\u5f00\u59cb\u3002",
		"\u6211\u5148\u628a\u8fd9\u4ef6\u4e8b\u653e\u6162\u4e00\u70b9\uff0c\u966a\u4f60\u627e\u4e00\u4e2a\u66f4\u5bb9\u6613\u52a8\u7684\u8d77\u70b9\u3002",
		"\u6211\u5148\u628a\u8fd9\u4ef6\u4e8b\u5f80\u8f7b\u4e00\u70b9\u7684\u65b9\u5411\u632f\uff0c\u966a\u4f60\u627e\u4e00\u4e2a\u66f4\u597d\u8d77\u6b65\u7684\u70b9\u3002",
		"\u6211\u5148\u628a\u8fd9\u4ef6\u4e8b\u5f80\u8f7b\u4e00\u70b9\u7684\u65b9\u5411\u632f\uff0c\u966a\u4f60\u627e\u4e00\u4e2a\u66f4\u597d\u8d77\u6b65\u7684\u70b9\u3002",
	}) {
		t.Fatalf("unexpected warm receive sentence: %q", got)
	}
	if got := buildReceiveSentence("\u6211\u73b0\u5728\u5f88\u4e71", nil, "calm"); got != "\u6536\u5230\u3002\u6211\u5148\u653e\u6162\u4e00\u70b9\uff0c\u628a\u5b83\u8f7b\u8f7b\u68b3\u7406\u4e00\u4e0b\u3002" {
		t.Fatalf("unexpected calm receive sentence: %q", got)
	}
	if got := buildReceiveSentence("\u6211\u73b0\u5728\u5f88\u4e71", nil, "humorous"); got != "\u96f7\u8fbe\u5df2\u626b\u63cf\uff01\u6211\u5148\u628a\u8fd9\u56e2\u5f88\u4e71\u7684\u7ebf\u56e2\u62ce\u5f00\uff0c\u518d\u770b\u770b\u54ea\u513f\u80fd\u5f00\u5de5\u3002" {
		t.Fatalf("unexpected humorous receive sentence: %q", got)
	}

	if got := buildReplyQuestion(true, "warm"); !containsAny(got, []string{
		"\u8981\u4e0d\u8981\u6211\u628a\u8fd9\u51e0\u6b65\u6574\u7406\u8fdb\u8ba1\u5212\u91cc\uff1f\u5982\u679c\u8fd8\u662f\u91cd\uff0c\u6211\u4e5f\u53ef\u4ee5\u518d\u966a\u4f60\u7f29\u5c0f\u4e00\u70b9\u3002",
		"\u8981\u4e0d\u8981\u628a\u8fd9\u51e0\u6b65\u6536\u8fdb\u8ba1\u5212\uff0c\u6216\u8005\u6211\u518d\u966a\u4f60\u628a\u5b83\u7f29\u5c0f\u4e00\u70b9\uff1f",
		"\u8981\u4e0d\u8981\u5148\u628a\u8fd9\u51e0\u6b65\u8f7b\u8f7b\u6536\u8fdb\u8ba1\u5212\uff0c\u518d\u770b\u8981\u4e0d\u8981\u7ee7\u7eed\u7f29\u5c0f\u3002",
		"\u8981\u4e0d\u8981\u628a\u8fd9\u51e0\u6b65\u6536\u8fdb\u8ba1\u5212\uff0c\u6216\u8005\u6211\u518d\u966a\u4f60\u628a\u5b83\u7f29\u5c0f\u4e00\u70b9\uff1f",
		"\u8981\u4e0d\u8981\u5148\u628a\u8fd9\u51e0\u6b65\u6536\u6210\u4e00\u4e2a\u5c0f\u6bb5\u843d\uff0c\u518d\u770b\u8981\u4e0d\u8981\u7ee7\u7eed\u5f80\u4e0b\u8d70\uff1f",
		"\u8981\u4e0d\u8981\u5148\u628a\u8fd9\u51e0\u6b65\u8f7b\u8f7b\u6536\u8fdb\u8ba1\u5212\uff0c\u518d\u770b\u8981\u4e0d\u8981\u7ee7\u7eed\u7f29\u5c0f\u3002",
		"\u8981\u4e0d\u8981\u5148\u628a\u8fd9\u51e0\u6b65\u8f7b\u8f7b\u6536\u8fdb\u8ba1\u5212\uff0c\u518d\u770b\u8981\u4e0d\u8981\u7ee7\u7eed\u7f29\u5c0f\uff1f",
		"\u8981\u4e0d\u8981\u5148\u628a\u8fd9\u51e0\u6b65\u6536\u6210\u4e00\u4e2a\u5c0f\u6bb5\u843d\uff0c\u518d\u770b\u8981\u4e0d\u8981\u7ee7\u7eed\u5f80\u4e0b\u8d70\uff1f",
	}) {
		t.Fatalf("unexpected warm reply question: %q", got)
	}
	if got := buildReplyQuestion(true, "calm"); !containsAny(got, []string{
		"\u8981\u6536\u8fdb\u8ba1\u5212\uff0c\u8fd8\u662f\u7ee7\u7eed\u628a\u7b2c\u4e00\u6b65\u505a\u6781\u7b80\u5316\uff1f",
		"\u8981\u4e0d\u8981\u5148\u653e\u8fdb\u8ba1\u5212\uff0c\u8fd8\u662f\u518d\u628a\u7b2c\u4e00\u6b65\u7f29\u5f97\u66f4\u8f7b\u4e00\u70b9\uff1f",
	}) {
		t.Fatalf("unexpected calm reply question: %q", got)
	}
	if got := buildReplyQuestion(true, "humorous"); !containsAny(got, []string{
		"\u8981\u628a\u8fd9\u51e0\u4e2a\u5c0f\u602a\u6536\u8fdb\u8ba1\u5212\u5417\uff1f\u5acc\u91cd\u7684\u8bdd\u6211\u4eec\u7ee7\u7eed\u780d\u4e00\u5200\u3002",
		"\u8981\u628a\u8fd9\u51e0\u4e2a\u5c0f\u602a\u6536\u8fdb\u8ba1\u5212\uff0c\u8fd8\u662f\u518d\u780d\u4e00\u5200\u8ba9\u5b83\u4eec\u66f4\u8f7b\uff1f",
	}) {
		t.Fatalf("unexpected humorous reply question: %q", got)
	}

	if got := buildReplyQuestionForInput("\u4f60\u5e2e\u6211\u7406\u4e00\u4e0b", false, false, "warm"); !containsAny(got, []string{
		"\u8981\u4e0d\u8981\u5148\u628a\u5b83\u7406\u6210\u4e8c\u4e09\u6b65\uff0c\u770b\u770b\u54ea\u4e00\u6b65\u6700\u5bb9\u6613\u5148\u52a8\uff1f",
		"\u8981\u4e0d\u8981\u5148\u628a\u5b83\u7406\u6210\u51e0\u6b65\uff0c\u5148\u627e\u6700\u5bb9\u6613\u52a8\u7684\u90a3\u4e00\u5757\uff1f",
		"\u8981\u4e0d\u8981\u5148\u628a\u5b83\u7406\u6210\u4e09\u5c0f\u6b65\uff0c\u5148\u627e\u6700\u5bb9\u6613\u52a8\u7684\u90a3\u4e00\u6b65\uff1f",
		"\u8981\u4e0d\u8981\u5148\u628a\u5b83\u7406\u6210\u56db\u4e2a\u8f7b\u4e00\u70b9\u5c0f\u6b65\uff0c\u5148\u627e\u6700\u5bb9\u6613\u52a8\u7684\u90a3\u4e00\u6b65\uff1f",
		"\u4e09\u5c0f\u6b65",
		"\u6700\u5bb9\u6613\u52a8",
	}) {
		t.Fatalf("unexpected warm organize invite question: %q", got)
	}

	msgCalm := formatReplyMessage(reply, "calm")
	if msgCalm == "" {
		t.Fatal("expected calm formatted message")
	}
	if !containsAny(msgCalm, []string{"\u5f53\u524d\u805a\u7126\uff1a\u8054\u7cfb\u8001\u5e08\u95ee\u6e05\u695a\u8981\u6c42\u3002", "\u5148\u76ef\u4f4f\u8fd9\u4e00\u5757\uff1a\u8054\u7cfb\u8001\u5e08\u95ee\u6e05\u695a\u8981\u6c42\u3002"}) {
		t.Fatalf("expected calm message to contain a readable focus header, got %q", msgCalm)
	}
	if !containsAny(msgCalm, []string{"\u4f4e\u523a\u6fc0\u8d77\u6b65\u52a8\uff1a", "\u5148\u4ece\u8fd9\u51e0\u4e2a\u8f7b\u52a8\u4f5c\u5f00\u59cb\uff1a", "\u5148\u4ece\u6700\u5c0f\u7684\u4e00\u6b65\u5f00\u59cb\uff1a"}) {
		t.Fatalf("expected calm message to contain a readable suggestion header, got %q", msgCalm)
	}

	msgHumor := formatReplyMessage(reply, "humorous")
	if !containsAny(msgHumor, []string{"\u4eca\u65e5\u4e3b\u653b\u602a\u5df2\u88ab\u9501\u5b9a\uff1a\u8054\u7cfb\u8001\u5e08\u95ee\u6e05\u695a\u8981\u6c42\uff01", "\u8fd9\u4e00\u5173\u7684\u4e3b\u653b\u602a\u5df2\u7ecf\u70b9\u540d\uff1a\u8054\u7cfb\u8001\u5e08\u95ee\u6e05\u695a\u8981\u6c42\uff01"}) {
		t.Fatalf("expected humorous message to contain a readable goal header, got %q", msgHumor)
	}
	if !containsAny(msgHumor, []string{"\u7834\u5c40\u63a8\u8350\u8fde\u62db\uff1a", "\u5f00\u6253\u987a\u5e8f\u5efa\u8bae\uff1a"}) {
		t.Fatalf("expected humorous message to contain a readable suggestion header, got %q", msgHumor)
	}
}

func TestFormatReplyMessageWarmGoalIncludesThirdVariant(t *testing.T) {
	reply := &AnalyzeReply{
		Receive: "\u6536\u5230\u3002",
		Goal:    "\u8054\u7cfb\u8001\u5e08\u95ee\u6e05\u695a\u8981\u6c42",
		Suggestions: []TaskSuggestion{
			{Title: "\u6253\u5f00\u5bf9\u8bdd\u6846\u5199\u7b2c\u4e00\u53e5", Kind: "mainline"},
		},
		Question: "\u5148\u4ece\u54ea\u4e00\u6b65\u5f00\u59cb\uff1f",
	}

	got := formatReplyMessage(reply, "warm")
	if !containsAny(got, []string{
		"\u6211\u542c\u4e0b\u6765\uff0c\u4f60\u73b0\u5728\u6700\u60f3\u63a8\u8fdb\u7684\u662f\uff1a\u8054\u7cfb\u8001\u5e08\u95ee\u6e05\u695a\u8981\u6c42\u3002",
		"\u6211\u5148\u5e2e\u4f60\u76ef\u4f4f\u8fd9\u4ef6\u4e8b\uff1a\u8054\u7cfb\u8001\u5e08\u95ee\u6e05\u695a\u8981\u6c42\u3002",
		"\u6211\u5148\u628a\u6ce8\u610f\u529b\u653e\u5728\u8fd9\u4ef6\u4e8b\u4e0a\uff1a\u8054\u7cfb\u8001\u5e08\u95ee\u6e05\u695a\u8981\u6c42\u3002",
		"\u6211\u5148\u966a\u4f60\u76ef\u7d27\u8fd9\u4ef6\u4e8b\uff1a\u8054\u7cfb\u8001\u5e08\u95ee\u6e05\u695a\u8981\u6c42\u3002",
	}) {
		t.Fatalf("expected warm goal line to include a known variant, got %q", got)
	}
}

func TestFormatReplyMessageWarmHeaderIncludesThirdVariant(t *testing.T) {
	reply := &AnalyzeReply{
		Receive: "\u6536\u5230\u3002",
		Goal:    "seed-3",
		Suggestions: []TaskSuggestion{
			{Title: "\u5148\u505a\u4e00\u4ef6\u5c0f\u4e8b", Kind: "mainline"},
		},
		Question: "\u5148\u4ece\u54ea\u4e00\u6b65\u5f00\u59cb\uff1f",
	}

	got := formatReplyMessage(reply, "warm")
	if !containsAny(got, []string{"\u5148\u4ece\u6700\u8f7b\u7684\u4e00\u6b65\u5f00\u59cb\uff1a"}) {
		t.Fatalf("expected warm header to include the third variant, got %q", got)
	}
}

func TestFormatReplyMessageCalmHeaderIncludesThirdVariant(t *testing.T) {
	reply := &AnalyzeReply{
		Receive: "\u6536\u5230\u3002",
		Goal:    "test-2",
		Suggestions: []TaskSuggestion{
			{Title: "\u5148\u505a\u4e00\u4ef6\u5c0f\u4e8b", Kind: "mainline"},
		},
		Question: "\u5148\u4ece\u54ea\u4e00\u6b65\u5f00\u59cb\uff1f",
	}

	got := formatReplyMessage(reply, "calm")
	if !containsAny(got, []string{"\u5148\u4ece\u6700\u5c0f\u7684\u4e00\u6b65\u5f00\u59cb\uff1a"}) {
		t.Fatalf("expected calm header to include the third variant, got %q", got)
	}
}

func TestFormatReplyMessageWarmHeaderRemainsSemanticAcrossVariants(t *testing.T) {
	reply := &AnalyzeReply{
		Receive: "\u6536\u5230\u3002",
		Goal:    "seed-3",
		Suggestions: []TaskSuggestion{
			{Title: "\u5148\u505a\u4e00\u4ef6\u5c0f\u4e8b", Kind: "mainline"},
			{Title: "\u518d\u8865\u7b2c\u4e8c\u6b65", Kind: "bait"},
		},
		Question: "\u5148\u4ece\u54ea\u4e00\u6b65\u5f00\u59cb\uff1f",
	}

	got := formatReplyMessage(reply, "warm")
	if !containsAny(got, []string{
		"\u6211\u4eec\u53ef\u4ee5\u5148\u4ece\u8fd9\u51e0\u6b65\u5f00\u59cb\uff1a",
		"\u5148\u4ece\u8fd9\u51e0\u4e2a\u5c0f\u6b65\u9aa4\u5f00\u4e2a\u5934\uff1a",
		"\u5148\u4ece\u6700\u8f7b\u7684\u4e00\u6b65\u5f00\u59cb\uff1a",
	}) {
		t.Fatalf("expected warm header to stay semantic across variants, got %q", got)
	}
	if !containsAny(got, []string{
		"1. \u5148\u505a\u4e00\u4ef6\u5c0f\u4e8b",
		"2. \u518d\u8865\u7b2c\u4e8c\u6b65",
	}) {
		t.Fatalf("expected warm header block to keep numbered suggestions, got %q", got)
	}
}

func TestFormatReplyMessageKeepsStructureWhenWarmHeaderVariantChanges(t *testing.T) {
	reply := &AnalyzeReply{
		Receive: "\u6211\u5148\u5e2e\u4f60\u628a\u8fd9\u6bb5\u8bdd\u6536\u4e00\u6536\uff0c\u770b\u770b\u600e\u4e48\u66f4\u5bb9\u6613\u5f00\u59cb\u3002",
		Goal:    "seed-3",
		Suggestions: []TaskSuggestion{
			{Title: "\u5148\u505a\u4e00\u4ef6\u5c0f\u4e8b", Kind: "mainline"},
			{Title: "\u518d\u8865\u7b2c\u4e8c\u6b65", Kind: "bait"},
		},
		Question: "\u5148\u4ece\u54ea\u4e00\u6b65\u5f00\u59cb\uff1f",
	}

	got := formatReplyMessage(reply, "warm")
	if !containsAny(got, []string{
		"\u6211\u5148\u5e2e\u4f60\u628a\u8fd9\u6bb5\u8bdd\u6536\u4e00\u6536\uff0c\u770b\u770b\u600e\u4e48\u66f4\u5bb9\u6613\u5f00\u59cb\u3002",
		"\u6211\u5148\u966a\u4f60\u628a\u8fd9\u4ef6\u4e8b\u62c6\u8f7b\u4e00\u70b9\uff0c\u770b\u770b\u80fd\u4e0d\u80fd\u4ece\u4e00\u4e2a\u5c0f\u8d77\u70b9\u5f00\u59cb\u3002",
		"\u6211\u5148\u628a\u8fd9\u4ef6\u4e8b\u653e\u6162\u4e00\u70b9\uff0c\u966a\u4f60\u627e\u4e00\u4e2a\u66f4\u5bb9\u6613\u52a8\u7684\u8d77\u70b9\u3002",
		"\u6211\u5148\u628a\u8fd9\u4ef6\u4e8b\u5f80\u8f7b\u4e00\u70b9\u7684\u65b9\u5411\u632f\uff0c\u966a\u4f60\u627e\u4e00\u4e2a\u66f4\u597d\u8d77\u6b65\u7684\u70b9\u3002",
	}) {
		t.Fatalf("expected receive sentence to stay intact, got %q", got)
	}
	if !containsAny(got, []string{
		"\u6211\u5148\u628a\u6ce8\u610f\u529b\u653e\u5728\u8fd9\u4ef6\u4e8b\u4e0a\uff1aseed-3\u3002",
		"\u6211\u542c\u4e0b\u6765\uff0c\u4f60\u73b0\u5728\u6700\u60f3\u63a8\u8fdb\u7684\u662f\uff1aseed-3\u3002",
		"\u6211\u5148\u5e2e\u4f60\u76ef\u4f4f\u8fd9\u4ef6\u4e8b\uff1aseed-3\u3002",
		"\u6211\u5148\u966a\u4f60\u76ef\u7d27\u8fd9\u4ef6\u4e8b\uff1aseed-3\u3002",
	}) {
		t.Fatalf("expected goal sentence to stay intact, got %q", got)
	}
	if !containsAny(got, []string{
		"\u6211\u4eec\u53ef\u4ee5\u5148\u4ece\u8fd9\u51e0\u6b65\u5f00\u59cb\uff1a",
		"\u5148\u4ece\u8fd9\u51e0\u4e2a\u5c0f\u6b65\u9aa4\u5f00\u4e2a\u5934\uff1a",
		"\u5148\u4ece\u6700\u8f7b\u7684\u4e00\u6b65\u5f00\u59cb\uff1a",
	}) {
		t.Fatalf("expected warm header to remain present, got %q", got)
	}
	if !containsAny(got, []string{
		"1. \u5148\u505a\u4e00\u4ef6\u5c0f\u4e8b",
		"2. \u518d\u8865\u7b2c\u4e8c\u6b65",
	}) {
		t.Fatalf("expected numbered suggestions to remain present, got %q", got)
	}
	if !containsAny(got, []string{
		"\u5148\u4ece\u54ea\u4e00\u6b65\u5f00\u59cb\uff1f",
	}) {
		t.Fatalf("expected question to stay intact, got %q", got)
	}
}
