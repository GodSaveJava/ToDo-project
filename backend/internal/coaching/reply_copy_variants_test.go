package coaching

import "testing"

func TestBuildReceiveSentenceUsesDeterministicVariants(t *testing.T) {
	gotStable := buildReceiveSentence("alpha", nil, "warm")
	gotAgain := buildReceiveSentence("alpha", nil, "warm")
	if gotStable == "" {
		t.Fatal("expected non-empty receive sentence")
	}
	if gotStable != gotAgain {
		t.Fatalf("expected same seed to choose same receive variant, got %q and %q", gotStable, gotAgain)
	}
}

func TestBuildReplyQuestionUsesBranchSpecificVariants(t *testing.T) {
	gotStable := buildReplyQuestion(false, "warm")
	gotVariant := buildReplyQuestion(true, "warm")
	if !containsAny(gotStable, []string{"main thing", "current state"}) {
		t.Fatalf("expected no-suggestion question to ask for clarification, got %q", gotStable)
	}
	if !containsAny(gotVariant, []string{"plan", "shrink"}) {
		t.Fatalf("expected suggestion question to mention planning or shrinking, got %q", gotVariant)
	}
	if gotStable == gotVariant {
		t.Fatalf("expected different branches to choose different questions, got %q", gotStable)
	}
}
