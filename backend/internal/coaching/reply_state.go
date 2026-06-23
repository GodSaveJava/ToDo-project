package coaching

import "strings"

func resolvePlanLocked(input string, analyzeCtx AnalyzeContext) bool {
	text := strings.TrimSpace(input)
	if text == "" {
		return analyzeCtx.PlanLocked
	}
	if prefersNoPlanYetInput(text) || prefersTalkingOnlyInput(text) {
		return true
	}
	if explicitlyReleasesPlanLock(text) {
		return false
	}
	return analyzeCtx.PlanLocked
}

func explicitlyReleasesPlanLock(input string) bool {
	text := strings.TrimSpace(input)
	if text == "" {
		return false
	}
	return containsAny(text, []string{
		"加入计划",
		"加进计划",
		"加到计划",
		"放进计划",
		"收进计划",
		"整理进计划",
		"定进计划",
		"就加进计划",
		"可以加进计划",
		"那就加入计划",
	})
}

func prefersTalkingOnlyInput(input string) bool {
	text := strings.TrimSpace(input)
	if text == "" {
		return false
	}
	if prefersNoPlanYetInput(text) || hasExplicitOrganizeInvite(text) {
		return false
	}
	return containsAny(text, []string{
		"先别给我计划",
		"先不要给我计划",
		"先别加到计划",
		"先不要加到计划",
		"先别整理进计划",
		"先不要整理进计划",
		"只是想说一说",
		"只是想先说说",
		"先聊聊",
		"先说说",
		"先别太快给我方案",
		"别太快给我方案",
		"先吐槽一下",
		"先抱怨一下",
	})
}

func prefersRefineBeforePlanInput(input string) bool {
	text := strings.TrimSpace(input)
	if text == "" {
		return false
	}
	if extractPriorityFocusText(text) != "" || hasExplicitOrganizeInvite(text) {
		return false
	}
	if hasMixedTaskDomainsWithoutPriority(text) {
		return true
	}
	lower := strings.ToLower(text)
	return containsAny(lower, []string{
		"很乱",
		"乱掉了",
		"很多事情压着",
		"不知道先做哪个",
		"不知道先动哪个",
		"不知道先做哪件",
		"不知道先做哪部分",
		"不知道先弄哪个",
		"不知道先弄哪件",
	})
}

func prefersNoPlanYetInput(input string) bool {
	text := strings.TrimSpace(input)
	if text == "" {
		return false
	}
	return containsAny(text, []string{
		"还不想立刻加进计划",
		"还不想立刻加到计划",
		"还不想加进计划",
		"还不想加到计划",
		"先别加进计划",
		"先别加到计划",
		"先不要加进计划",
		"先不要加到计划",
		"先别整理进计划",
		"先不要整理进计划",
		"不用现在加到计划",
		"不用现在加进计划",
		"不用现在放进计划",
		"不用现在给我计划",
		"先听我说完",
	})
}

func hasExplicitOrganizeInvite(input string) bool {
	text := strings.TrimSpace(input)
	if text == "" {
		return false
	}
	return containsAny(text, []string{
		"帮我理一下",
		"帮我整理",
		"你也可以帮我",
		"你帮我拆一下",
		"一起想下一步",
		"到底该怎么开始",
		"该怎么开始",
		"怎么开始",
		"怎么开",
		"理成两步",
		"理成两三步",
		"拆成两步",
		"拆成两三步",
		"拆第一步",
		"拆一下第一步",
		"先帮我拆第一步",
		"第一步就行",
		"收成两步",
		"收成两三步",
		"先看看怎么开",
	})
}
