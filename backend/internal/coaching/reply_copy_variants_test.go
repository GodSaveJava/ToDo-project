package coaching

import "testing"

func TestBuildReceiveSentenceUsesDeterministicVariants(t *testing.T) {
	gotStable := buildReceiveSentence("alpha", nil, "warm")
	gotVariant := buildReceiveSentence("gamma", nil, "warm")
	if !containsAny(gotStable, []string{"我先帮你把这段话收一收", "拆轻一点", "放慢一点", "更容易动的起点"}) {
		t.Fatalf("expected stable warm receive sentence to use a known variant, got %q", gotStable)
	}
	if !containsAny(gotVariant, []string{"我先帮你把这段话收一收", "拆轻一点", "放慢一点", "更容易动的起点", "往轻一点的方向挪", "更好起步的点"}) {
		t.Fatalf("expected variant warm receive sentence to pick a known variant, got %q", gotVariant)
	}
	if gotStable == gotVariant {
		t.Fatalf("expected different seeds to choose different receive variants, got %q", gotStable)
	}
}

func TestBuildReplyQuestionUsesDeterministicVariants(t *testing.T) {
	gotStable := buildReplyQuestion(false, "warm")
	gotVariant := buildReplyQuestion(true, "warm")
	if !containsAny(gotStable, []string{
		"你想先告诉我最想推进的那件事",
		"再陪你顺一顺",
	}) {
		t.Fatalf("expected stable warm question to use a known copy, got %q", gotStable)
	}
	if !containsAny(gotVariant, []string{
		"收进计划",
		"继续缩小",
	}) {
		t.Fatalf("expected variant warm question to use a known copy, got %q", gotVariant)
	}
	if gotStable == gotVariant {
		t.Fatalf("expected different branches to choose different questions, got %q", gotStable)
	}
}
