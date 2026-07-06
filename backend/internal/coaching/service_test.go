package coaching

import (
	"context"
	"strings"
	"testing"
	"time"

	"chatflow-backend/internal/data"
	"chatflow-backend/internal/store"
)

func TestAnalyzeBuildsReplyAndActions(t *testing.T) {
	svc := NewService(store.NewMemory(), data.NewMemoryTaskStore(), nil)
	result, err := svc.Analyze(
		context.Background(),
		1,
		"I need to write a report tomorrow.",
		defaultProfile(),
	)
	if err != nil {
		t.Fatal(err)
	}
	if result.Reply == nil || strings.TrimSpace(result.Reply.Message) == "" {
		t.Fatalf("expected conversational reply, got %#v", result.Reply)
	}
	if len(result.Actions) == 0 {
		t.Fatal("expected default reply actions")
	}
	if result.Stage != StagePlanReady {
		t.Fatalf("expected stage plan_ready, got %s", result.Stage)
	}
	if result.FocusDomain != "report" {
		t.Fatalf("expected focus domain report, got %q", result.FocusDomain)
	}
	if strings.TrimSpace(result.FocusGoal) == "" {
		t.Fatal("expected non-empty focus goal")
	}
}

func TestResolveAnalyzeStage(t *testing.T) {
	tests := []struct {
		name       string
		input      string
		planLocked bool
		want       AnalyzeStage
	}{
		{name: "plan locked stays refine only", input: "anything", planLocked: true, want: StageRefineOnly},
		{name: "organize invite opens soft refine", input: "please break this down into first steps", want: StageSoftRefineWithJoinAvailable},
		{name: "mixed tasks stay refine only", input: "resume email ppt all need work", want: StageRefineOnly},
		{name: "default becomes plan ready", input: "write a report", want: StagePlanReady},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := resolveAnalyzeStage(tt.input, tt.planLocked)
			if got != tt.want {
				t.Fatalf("resolveAnalyzeStage(%q, %v) = %q, want %q", tt.input, tt.planLocked, got, tt.want)
			}
		})
	}
}

func TestResolvePlanLockedHonorsNoPlanYetAndExplicitRelease(t *testing.T) {
	if !resolvePlanLocked("no plan yet, I just want to talk", AnalyzeContext{}) {
		t.Fatal("expected talk-only input to lock plan")
	}
	if resolvePlanLocked("add to plan", AnalyzeContext{PlanLocked: true}) {
		t.Fatal("expected explicit release to unlock plan")
	}
}

func TestCollectTaskDomainsUsesSharedRuleSet(t *testing.T) {
	got := collectTaskDomains("revise resume, reply email, prepare ppt")
	want := []string{"ppt", "email", "resume"}
	if len(got) != len(want) {
		t.Fatalf("expected %d detected domains, got %#v", len(want), got)
	}
	for _, domain := range want {
		found := false
		for _, item := range got {
			if item == domain {
				found = true
				break
			}
		}
		if !found {
			t.Fatalf("expected shared rule set to include %q, got %#v", domain, got)
		}
	}
}

func TestDoneSummary(t *testing.T) {
	taskStore := data.NewMemoryTaskStore()
	svc := NewService(store.NewMemory(), taskStore, nil)
	ctx := context.Background()
	item, err := taskStore.Create(ctx, 1, "Clear desk")
	if err != nil {
		t.Fatal(err)
	}
	done := true
	_, err = taskStore.Update(ctx, 1, item.ID, nil, &done)
	if err != nil {
		t.Fatal(err)
	}
	summary, err := svc.DoneSummary(ctx, 1, time.Now().UTC())
	if err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(summary, "Today you completed") {
		t.Fatalf("expected summary header, got %q", summary)
	}
	if !strings.Contains(summary, "Clear desk") {
		t.Fatalf("expected completed task title in summary, got %q", summary)
	}
}

func TestBuildReplyQuestionForInputStaysRefineOnlyWhenPlanLocked(t *testing.T) {
	got := buildReplyQuestionForInput("no plan yet", true, true, "warm")
	if strings.Contains(strings.ToLower(got), "add this to the plan") ||
		strings.Contains(strings.ToLower(got), "put it in the plan") {
		t.Fatalf("expected plan-locked question to avoid plan prompt, got %q", got)
	}
	if !containsAny(strings.ToLower(got), []string{"no rush", "no plan yet", "refining"}) {
		t.Fatalf("expected plan-locked question to stay refine-only, got %q", got)
	}
}

func TestParseLLMSuggestionsTrimsJSONFenceAndSanitizes(t *testing.T) {
	raw := "```json\n{\"suggestions\":[{\"title\":\"suggestion: Open the report doc\",\"kind\":\"bait\"},{\"title\":\"stay positive\",\"kind\":\"mainline\"}]}\n```"
	got := parseLLMSuggestions(raw, "I need to write a report but it is hard to start")
	if len(got) == 0 {
		t.Fatal("expected parsed llm suggestions")
	}
	if got[0].Title != "Open the report doc" {
		t.Fatalf("expected fenced JSON to be parsed and title normalized, got %#v", got)
	}
	for _, item := range got {
		if strings.EqualFold(item.Title, "stay positive") {
			t.Fatalf("expected motivational filler to be filtered after parse, got %#v", got)
		}
	}
}

func TestSanitizeSuggestionsPrefersMainlineAndFiltersBadBait(t *testing.T) {
	got := sanitizeSuggestions([]llmSuggestion{
		{Title: "Open the report doc", Kind: "bait"},
		{Title: "Finish the whole report", Kind: "bait"},
		{Title: "List three points", Kind: "bait"},
		{Title: "Drink water", Kind: "recovery"},
	}, "I need to write a report but it is hard to start")
	if len(got) < 3 {
		t.Fatalf("expected suggestions, got %#v", got)
	}
	if got[0].Kind != "mainline" || containsAny(strings.ToLower(got[0].Title), []string{"finish the whole"}) {
		t.Fatalf("expected first suggestion to be a normalized mainline, got %#v", got[0])
	}
}

func TestAnalyzeStageContractRefineOnlySuppressesJoinPlan(t *testing.T) {
	svc := NewService(store.NewMemory(), data.NewMemoryTaskStore(), nil)
	result, err := svc.Analyze(
		context.Background(),
		1,
		"I have too many things and do not know what to do first",
		defaultProfile(),
	)
	if err != nil {
		t.Fatal(err)
	}
	if result.Stage != StageRefineOnly {
		t.Fatalf("expected refine_only stage, got %q", result.Stage)
	}
	for _, action := range result.Actions {
		if action == ActionJoinPlan {
			t.Fatalf("expected refine_only stage to suppress join_plan, got %#v", result.Actions)
		}
	}
}

func TestBuildReplyActionsDerivedFromStage(t *testing.T) {
	tests := []struct {
		name  string
		stage AnalyzeStage
	}{
		{name: "refine_only stays compact", stage: StageRefineOnly},
		{name: "soft_refine keeps actions available", stage: StageSoftRefineWithJoinAvailable},
		{name: "plan_ready keeps a full action set", stage: StagePlanReady},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := buildReplyActions(tt.stage)
			if len(got) < 3 {
				t.Fatalf("expected at least 3 actions, got %#v", got)
			}
			for _, want := range []ReplyAction{ActionKeepTalking, ActionMakeLighter, ActionWrongGoal} {
				found := false
				for _, action := range got {
					if action == want {
						found = true
						break
					}
				}
				if !found {
					t.Fatalf("expected stage %q to keep %q available, got %#v", tt.stage, want, got)
				}
			}
			if tt.stage == StageRefineOnly {
				for _, a := range got {
					if a == ActionJoinPlan {
						t.Fatalf("expected refine_only stage to suppress join_plan, got %#v", got)
					}
				}
			}
		})
	}
}

func TestCoachingAnalyzeSystemPromptRemainsStructured(t *testing.T) {
	if !strings.Contains(coachingAnalyzeSystemPrompt, "ADHD-friendly task coach") {
		t.Fatalf("expected coaching prompt to include role description")
	}
	if !strings.Contains(coachingAnalyzeSystemPrompt, "JSON only") {
		t.Fatalf("expected coaching prompt to require JSON-only output")
	}
	if !strings.Contains(coachingAnalyzeSystemPrompt, "\"kind\":\"mainline|bait|recovery\"") {
		t.Fatalf("expected coaching prompt to pin the output schema")
	}
}
