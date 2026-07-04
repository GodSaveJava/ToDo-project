package coaching

import (
	"context"
	"strings"
	"testing"
	"time"

	"chatflow-backend/internal/data"
	"chatflow-backend/internal/store"
)

func TestAnalyzeClassifiesSuggestions(t *testing.T) {
	svc := NewService(store.NewMemory(), data.NewMemoryTaskStore(), nil)
	result, err := svc.Analyze(
		context.Background(),
		1,
		"1. 写项目大纲\n2. 喝水休息一会\n3. 整理邮件",
		defaultProfile(),
	)
	if err != nil {
		t.Fatal(err)
	}
	if len(result.Suggestions) < 2 {
		t.Fatalf("expected >=2 suggestions, got %d", len(result.Suggestions))
	}
	if result.Suggestions[0].Kind != "mainline" {
		t.Fatalf("expected first kind mainline, got %s", result.Suggestions[0].Kind)
	}
}

func TestAnalyzeNudgeFrequency(t *testing.T) {
	svc := NewService(store.NewMemory(), data.NewMemoryTaskStore(), nil)
	profile := defaultProfile()
	profile.NudgeFrequency = 3
	text := "我先刷手机，等会再做"

	r1, err := svc.Analyze(context.Background(), 7, text, profile)
	if err != nil {
		t.Fatal(err)
	}
	r2, err := svc.Analyze(context.Background(), 7, text, profile)
	if err != nil {
		t.Fatal(err)
	}
	r3, err := svc.Analyze(context.Background(), 7, text, profile)
	if err != nil {
		t.Fatal(err)
	}
	if r1.Rule != nil || r2.Rule != nil {
		t.Fatalf("expected first two calls no nudge, got r1=%v r2=%v", r1.Rule, r2.Rule)
	}
	if r3.Rule == nil || r3.Rule.Type != RuleSoftNudge {
		t.Fatalf("expected third call emits soft nudge, got %#v", r3.Rule)
	}
}

func TestAnalyzeBuildsReplyAndActions(t *testing.T) {
	svc := NewService(store.NewMemory(), data.NewMemoryTaskStore(), nil)
	result, err := svc.Analyze(
		context.Background(),
		1,
		"我要写周五交的报告，但现在不知道从哪里开始。",
		defaultProfile(),
	)
	if err != nil {
		t.Fatal(err)
	}
	if result.Reply == nil {
		t.Fatal("expected conversational reply")
	}
	if result.Reply.Message == "" {
		t.Fatal("expected reply message")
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
		{name: "plan locked stays refine only", input: "随便说说", planLocked: true, want: StageRefineOnly},
		{name: "organize invite opens soft refine", input: "你先帮我理成两三步看看", want: StageSoftRefineWithJoinAvailable},
		{name: "default becomes plan ready", input: "我要写周五的报告", want: StagePlanReady},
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
	if !resolvePlanLocked("先别给我计划，我只是想说一说", AnalyzeContext{}) {
		t.Fatal("expected talk-only input to lock plan")
	}
	if resolvePlanLocked("可以，你把这几步加入计划里吧", AnalyzeContext{PlanLocked: true}) {
		t.Fatal("expected explicit release to unlock plan")
	}
}

func TestResolveTaskDomainPrefersFocusedCommunicationContext(t *testing.T) {
	got := resolveTaskDomain(
		"我一直在说这份报告很烦，但其实更卡在要不要先联系老师问清楚要求",
		"联系老师问清楚报告要求",
	)
	if got != "contact" {
		t.Fatalf("expected contact domain to win over background report words, got %q", got)
	}
}

func TestCollectTaskDomainsUsesSharedRuleSet(t *testing.T) {
	got := collectTaskDomains("我今天要改简历、回邮件、还得准备明天汇报")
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
	item, err := taskStore.Create(ctx, 1, "整理桌面")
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
	if !strings.Contains(summary, "今天你完成了") {
		t.Fatalf("expected readable summary header, got %q", summary)
	}
	if !strings.Contains(summary, "整理桌面") {
		t.Fatalf("expected completed task title in summary, got %q", summary)
	}
}

func TestBuildDoneSummaryProducesReadableChineseOutput(t *testing.T) {
	got := buildDoneSummary([]string{"整理桌面", "回重要邮件"})
	if !strings.Contains(got, "今天你完成了 2 件事") {
		t.Fatalf("expected readable count summary, got %q", got)
	}
	if !strings.Contains(got, "整理桌面") || !strings.Contains(got, "回重要邮件") {
		t.Fatalf("expected completed task titles in summary, got %q", got)
	}
	if !strings.Contains(got, "继续保持这个节奏就很好") {
		t.Fatalf("expected readable closing copy, got %q", got)
	}
}

func TestBuildReplyQuestionForInputStaysRefineOnlyWhenPlanLocked(t *testing.T) {
	got := buildReplyQuestionForInput("先别给我计划，我只是想说一说", true, true, "warm")
	if containsAny(got, []string{"加入计划", "整理进计划"}) {
		t.Fatalf("expected plan-locked question to avoid plan prompt, got %q", got)
	}
	if !containsAny(got, []string{"先不急着定下来", "理顺一点", "最卡的是哪一块"}) {
		t.Fatalf("expected plan-locked question to stay refine-only, got %q", got)
	}
}

func TestParseLLMSuggestionsTrimsJSONFenceAndSanitizes(t *testing.T) {
	raw := "```json\n{\"suggestions\":[{\"title\":\"建议： 打开文档写标题\",\"kind\":\"bait\"},{\"title\":\"保持积极\",\"kind\":\"mainline\"}]}\n```"
	got := parseLLMSuggestions(raw, "我要写一份报告，但现在很难开始")
	if len(got) == 0 {
		t.Fatal("expected parsed llm suggestions")
	}
	if got[0].Title != "打开文档写标题" {
		t.Fatalf("expected fenced JSON to be parsed and title normalized, got %#v", got)
	}
	for _, item := range got {
		if item.Title == "保持积极" {
			t.Fatalf("expected motivational filler to be filtered after parse, got %#v", got)
		}
	}
}

func TestSanitizeSuggestionsPrefersMainlineAndFiltersBadBait(t *testing.T) {
	got := sanitizeSuggestions([]llmSuggestion{
		{Title: "打开报告文档", Kind: "bait"},
		{Title: "完成整份报告", Kind: "bait"},
		{Title: "列出三个要点", Kind: "bait"},
		{Title: "喝一口水", Kind: "recovery"},
	}, "我要写一份报告，但现在很难开始")
	if len(got) < 4 {
		t.Fatalf("expected at least 4 suggestions, got %d", len(got))
	}
	if got[0].Kind != "mainline" || containsAny(got[0].Title, []string{"完成", "整份"}) {
		t.Fatalf("expected first suggestion to be a normalized mainline, got %#v", got[0])
	}

	mainlineCount := 0
	baitCount := 0
	recoveryCount := 0
	for _, item := range got {
		switch item.Kind {
		case "mainline":
			mainlineCount++
		case "bait":
			baitCount++
		case "recovery":
			recoveryCount++
		}
	}
	if mainlineCount < 2 {
		t.Fatalf("expected at least 2 mainlines after normalization, got %#v", got)
	}
	if baitCount < 1 {
		t.Fatalf("expected at least 1 bait after filtering, got %#v", got)
	}
	if recoveryCount != 1 {
		t.Fatalf("expected recovery suggestion to stay recovery, got %#v", got)
	}
}

func TestSanitizeSuggestionsKeepsLLMContextualBait(t *testing.T) {
	got := sanitizeSuggestions([]llmSuggestion{
		{Title: "确定报告要回答的问题", Kind: "mainline"},
		{Title: "先给报告起一个临时标题", Kind: "bait"},
	}, "我要写周五交的报告，但现在不知道从哪里开始")
	if len(got) < 2 {
		t.Fatalf("expected LLM bait to survive sanitization, got %#v", got)
	}
	if got[1].Kind != "bait" {
		t.Fatalf("expected contextual LLM bait, got %#v", got[1])
	}
}

func TestSanitizeSuggestionsKeepsHomeworkBaitWithoutStarterKeywords(t *testing.T) {
	got := sanitizeSuggestions([]llmSuggestion{
		{Title: "先做数学作业", Kind: "mainline"},
		{Title: "先看数学作业第一题", Kind: "bait"},
	}, "明天作业好多，我好累")
	foundBait := false
	for _, item := range got {
		if item.Kind == "bait" && containsAny(item.Title, []string{"第一题", "数学"}) {
			foundBait = true
		}
		if item.Title == "打开文档写标题" {
			t.Fatalf("expected no rule-derived report bait, got %#v", got)
		}
	}
	if !foundBait {
		t.Fatalf("expected homework contextual bait to remain, got %#v", got)
	}
}

func TestSanitizeSuggestionsSkipsGenericReportTemplatesForHomework(t *testing.T) {
	got := sanitizeSuggestions([]llmSuggestion{
		{Title: "先做数学作业", Kind: "mainline"},
		{Title: "把书桌收拾一下", Kind: "mainline"},
	}, "明天作业好多，我好累")
	for _, item := range got {
		if item.Title == "打开文档写标题" || item.Title == "列出2个你已经知道的要点" {
			t.Fatalf("expected homework context to skip report templates, got %#v", got)
		}
	}
}

func TestNormalizeSuggestionTitleStripsCommonPrefixesAndBullets(t *testing.T) {
	got := normalizeSuggestionTitle("- 建议： 打开文档写标题")
	if got != "打开文档写标题" {
		t.Fatalf("expected normalized suggestion title, got %q", got)
	}
}

func TestNormalizeMainlineTitleRewritesOversizedReportOutcome(t *testing.T) {
	got := normalizeMainlineTitle("完成整份报告", "我要写周五交的报告，但现在不知道怎么开始")
	if got != "确定这份内容最想回答的核心问题" {
		t.Fatalf("expected oversized report outcome to rewrite to starter mainline, got %q", got)
	}
}

func TestNormalizeSuggestionKindDowngradesInvalidBaitAndMarksRecovery(t *testing.T) {
	if got := normalizeSuggestionKind("bait", "刷视频放松一下"); got != "mainline" {
		t.Fatalf("expected invalid bait to downgrade to mainline, got %q", got)
	}
	if got := normalizeSuggestionKind("mainline", "喝一口水再回来"); got != "recovery" {
		t.Fatalf("expected recovery wording to normalize as recovery, got %q", got)
	}
}

func TestSanitizeSuggestionsFiltersMotivationalFillerButKeepsRealWork(t *testing.T) {
	got := sanitizeSuggestions([]llmSuggestion{
		{Title: "保持积极", Kind: "mainline"},
		{Title: "打开文档写标题", Kind: "bait"},
		{Title: "确定报告要回答的核心问题", Kind: "mainline"},
	}, "我要写周五交的报告，但现在不知道从哪里开始")

	if len(got) == 0 {
		t.Fatal("expected real work suggestions to survive filler filtering")
	}
	for _, item := range got {
		if item.Title == "保持积极" {
			t.Fatalf("expected motivational filler to be filtered out, got %#v", got)
		}
	}
}

func TestAnalyzeAvoidsEchoingReportInputAsSuggestion(t *testing.T) {
	svc := NewService(store.NewMemory(), data.NewMemoryTaskStore(), nil)
	result, err := svc.Analyze(
		context.Background(),
		1,
		"我要写周五的报告，但我不知道怎么开始",
		defaultProfile(),
	)
	if err != nil {
		t.Fatal(err)
	}
	if len(result.Suggestions) < 2 {
		t.Fatalf("expected at least 2 suggestions, got %#v", result.Suggestions)
	}
	first := result.Suggestions[0]
	if first.Kind != "mainline" {
		t.Fatalf("expected first suggestion to be mainline, got %#v", first)
	}
	if containsAny(first.Title, []string{"不知道", "怎么开始", "周五交了报告"}) {
		t.Fatalf("expected first suggestion to be rewritten instead of echoing input, got %#v", first)
	}
	if !containsAny(first.Title, []string{"核心问题", "先推进哪一部分"}) {
		t.Fatalf("expected first suggestion to be a concrete starting mainline, got %#v", first)
	}
	foundSupport := false
	for _, item := range result.Suggestions {
		if containsAny(item.Title, []string{"要点", "列出2个", "列出3个"}) {
			foundSupport = true
			break
		}
	}
	if !foundSupport {
		t.Fatalf("expected report support suggestion, got %#v", result.Suggestions)
	}
}

func TestAnalyzeComplaintThenRealBlockerPrefersLaterCommunicationFocus(t *testing.T) {
	svc := NewService(store.NewMemory(), data.NewMemoryTaskStore(), nil)
	result, err := svc.Analyze(
		context.Background(),
		1,
		"我一直在说这份报告很烦，但其实更卡在要不要先联系老师问清楚要求",
		defaultProfile(),
	)
	if err != nil {
		t.Fatal(err)
	}
	if len(result.Suggestions) < 2 {
		t.Fatalf("expected at least 2 suggestions, got %#v", result.Suggestions)
	}
	first := result.Suggestions[0]
	if !containsAny(first.Title, []string{"问清楚", "确认", "联系", "消息", "邮件"}) {
		t.Fatalf("expected later communication blocker to win over earlier report complaint, got %#v", first)
	}
	for _, item := range result.Suggestions[1:] {
		if item.Title == "打开文档写标题" {
			t.Fatalf("expected communication-focused suggestions not to fall back to report starter, got %#v", result.Suggestions)
		}
	}
}

func TestSanitizeSuggestionsLocksDerivedSupportToFocusedDomain(t *testing.T) {
	result := sanitizeSuggestions([]llmSuggestion{
		{Title: "联系老师问清楚报告要求", Kind: "mainline"},
		{Title: "先写一句最想问老师的话", Kind: "bait"},
	}, "我一直在说这份报告很烦，但其实更卡在要不要先联系老师问清楚要求")

	if len(result) < 2 {
		t.Fatalf("expected focused suggestions, got %#v", result)
	}
	if !containsAny(result[0].Title, []string{"问清楚", "联系", "确认"}) {
		t.Fatalf("expected first suggestion to stay on communication focus, got %#v", result[0])
	}

	foundLLMBait := false
	foundContactSupport := false
	for _, item := range result[1:] {
		if item.Title == "打开文档写标题" || item.Title == "列出2个你已经知道的要点" {
			t.Fatalf("expected focused communication suggestions not to fall back to report-derived support, got %#v", result)
		}
		if item.Kind == "bait" && containsAny(item.Title, []string{"想问", "老师", "一句"}) {
			foundLLMBait = true
		}
		if containsAny(item.Title, []string{"最想问的", "问题"}) {
			foundContactSupport = true
		}
	}
	if !foundLLMBait {
		t.Fatalf("expected LLM contact bait to remain, got %#v", result)
	}
	if !foundContactSupport {
		t.Fatalf("expected derived contact support suggestion, got %#v", result)
	}
}

func TestCoachingAnalyzeSystemPromptRemainsReadableAndStructured(t *testing.T) {
	excerpt := coachingAnalyzeSystemPrompt
	if len(excerpt) > 80 {
		excerpt = excerpt[:80]
	}
	if !strings.Contains(coachingAnalyzeSystemPrompt, "你是一个 ADHD 友好的任务教练") {
		t.Fatalf("expected coaching prompt to include readable role description, got %q", excerpt)
	}
	if !strings.Contains(coachingAnalyzeSystemPrompt, "只输出 JSON") {
		t.Fatalf("expected coaching prompt to require JSON-only output")
	}
	if !strings.Contains(coachingAnalyzeSystemPrompt, "\"kind\":\"mainline|bait|recovery\"") {
		t.Fatalf("expected coaching prompt to pin the output schema")
	}
	if containsAny(coachingAnalyzeSystemPrompt, []string{"闂", "婵", "濞", "閻", "缂"}) {
		t.Fatalf("expected coaching prompt not to contain mojibake markers")
	}
}

func TestAnalyzeStageContractRefineOnlySuppressesJoinPlan(t *testing.T) {
	svc := NewService(store.NewMemory(), data.NewMemoryTaskStore(), nil)
	result, err := svc.Analyze(
		context.Background(),
		1,
		"我现在很乱，不知道先做哪个",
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

func TestAnalyzeStageContractSoftRefineKeepsCoreActionsAvailable(t *testing.T) {
	svc := NewService(store.NewMemory(), data.NewMemoryTaskStore(), nil)
	result, err := svc.Analyze(
		context.Background(),
		1,
		"你先帮我理成两三步看看这个PPT怎么开",
		defaultProfile(),
	)
	if err != nil {
		t.Fatal(err)
	}
	if result.Stage != StageSoftRefineWithJoinAvailable {
		t.Fatalf("expected soft_refine_with_join_available, got %q", result.Stage)
	}
	for _, want := range []ReplyAction{ActionKeepTalking, ActionMakeLighter, ActionWrongGoal} {
		found := false
		for _, action := range result.Actions {
			if action == want {
				found = true
				break
			}
		}
		if !found {
			t.Fatalf("expected soft refine stage to expose %q, got %#v", want, result.Actions)
		}
	}
}

func TestAnalyzeReplyFocusDomainStaysAlignedWithGoal(t *testing.T) {
	svc := NewService(store.NewMemory(), data.NewMemoryTaskStore(), nil)
	result, err := svc.Analyze(
		context.Background(),
		1,
		"我一直在说这份报告很烦，但其实更卡在要不要先联系老师问清楚要求",
		defaultProfile(),
	)
	if err != nil {
		t.Fatal(err)
	}
	if result.FocusDomain != "contact" {
		t.Fatalf("expected focus domain contact, got %q", result.FocusDomain)
	}
	if result.Reply == nil {
		t.Fatal("expected conversational reply")
	}
	if !containsAny(result.FocusGoal, []string{"联系", "问清楚", "确认"}) {
		t.Fatalf("expected focus goal to stay in communication context, got %q", result.FocusGoal)
	}
	for _, item := range result.Suggestions {
		if containsAny(item.Title, []string{"打开文档写标题", "文档", "报告标题"}) {
			t.Fatalf("expected contact-focused suggestions not to drift back to report starters, got %#v", result.Suggestions)
		}
	}
}

func TestAnalyzeFallbackDoesNotEscalateMixedTasksWithoutPriority(t *testing.T) {
	got := sanitizeSuggestions([]llmSuggestion{
		{Title: "列出三项任务的具体子步骤", Kind: "mainline"},
		{Title: "确定每项任务的优先级顺序", Kind: "mainline"},
	}, "我今天要改简历、回邮件、还得准备明天汇报，现在脑子很乱，不知道先动哪个")
	if len(got) < 2 {
		t.Fatalf("expected fallback suggestions, got %#v", got)
	}
	if got[0].Title != "确定先推进哪一部分" {
		t.Fatalf("expected fallback to normalize mixed-task input to generic prioritization, got %#v", got)
	}
	if got[1].Title != "写下现在最急的1件事" {
		t.Fatalf("expected fallback to keep lightweight prioritization support, got %#v", got)
	}
}

func TestBuildReplyActionsSuppressesJoinPlanWhenLocked(t *testing.T) {
	got := buildReplyActions(StageRefineOnly)
	if len(got) != 3 {
		t.Fatalf("expected refine-only action set, got %#v", got)
	}
	for _, action := range got {
		if action == ActionJoinPlan {
			t.Fatalf("expected join plan to be suppressed, got %#v", got)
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

func TestFocusDomainAlwaysMatchesFinalGoal(t *testing.T) {
	// Regression: when reply overrides FocusGoal to a communication goal,
	// FocusDomain must follow the final goal instead of the initial background domain.
	svc := NewService(store.NewMemory(), data.NewMemoryTaskStore(), nil)
	result, err := svc.Analyze(
		context.Background(),
		1,
		"我一直在说这份报告很烦，但其实更卡在要不要先联系老师问清楚要求",
		defaultProfile(),
	)
	if err != nil {
		t.Fatal(err)
	}
	if !containsAny(result.FocusGoal, []string{"联系", "问清楚", "确认"}) {
		t.Fatalf("expected communication-related focus goal, got %q", result.FocusGoal)
	}
	if result.FocusDomain != "contact" {
		t.Fatalf("expected focus domain 'contact' to match goal %q, got %q", result.FocusGoal, result.FocusDomain)
	}
}

func TestToneSpecificReplyCopy(t *testing.T) {
	ruleSoftNudge := &RuleDecision{Type: RuleSoftNudge}
	receiveCalm := buildReceiveSentence("随便写点", ruleSoftNudge, "calm")
	receiveHumor := buildReceiveSentence("随便写点", ruleSoftNudge, "humorous")
	receiveWarm := buildReceiveSentence("随便写点", ruleSoftNudge, "warm")

	if receiveCalm == receiveHumor || receiveCalm == receiveWarm || receiveHumor == receiveWarm {
		t.Fatalf("expected different receive sentences for different tones under RuleSoftNudge, got calm=%q humor=%q warm=%q", receiveCalm, receiveHumor, receiveWarm)
	}

	qCalm := buildReplyQuestion(true, "calm")
	qHumor := buildReplyQuestion(true, "humorous")
	qWarm := buildReplyQuestion(true, "warm")

	if qCalm == qHumor || qCalm == qWarm || qHumor == qWarm {
		t.Fatalf("expected different reply questions for different tones, got calm=%q humor=%q warm=%q", qCalm, qHumor, qWarm)
	}

	reply := &AnalyzeReply{
		Receive: "收到",
		Goal:    "写报告",
		Suggestions: []TaskSuggestion{
			{Title: "打开电脑写标题", Kind: "mainline"},
		},
		Question: "准备好了吗？",
	}

	msgCalm := formatReplyMessage(reply, "calm")
	msgHumor := formatReplyMessage(reply, "humorous")
	msgWarm := formatReplyMessage(reply, "warm")

	if !containsAny(msgCalm, []string{"当前聚焦", "先盯住这一块"}) || !containsAny(msgCalm, []string{"低刺激起步动作", "先从这几个轻动作开始"}) {
		t.Errorf("calm message format invalid: %s", msgCalm)
	}
	if !containsAny(msgHumor, []string{"主攻怪", "这一关的主攻怪已经点名"}) || !containsAny(msgHumor, []string{"破局推荐连招", "开打顺序建议"}) {
		t.Errorf("humorous message format invalid: %s", msgHumor)
	}
	if !containsAny(msgWarm, []string{"最想推进的是", "先盯住这一块"}) || !containsAny(msgWarm, []string{"先从这几步开始", "先从这几个小步骤开个头"}) {
		t.Errorf("warm message format invalid: %s", msgWarm)
	}
}
