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
		"\u52a0\u5165\u8ba1\u5212",
		"\u52a0\u8fdb\u8ba1\u5212",
		"\u653e\u8fdb\u8ba1\u5212",
		"\u6536\u8fdb\u8ba1\u5212",
		"\u6574\u7406\u8fdb\u8ba1\u5212",
		"join plan",
		"add to plan",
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
		"\u5148\u522b\u7ed9\u6211\u8ba1\u5212",
		"\u5148\u4e0d\u8981\u7ed9\u6211\u8ba1\u5212",
		"\u5148\u522b\u52a0\u5230\u8ba1\u5212",
		"\u53ea\u662f\u60f3\u8bf4\u4e00\u8bf4",
		"\u5148\u804a\u804a",
		"\u5148\u8bf4\u8bf4",
		"just talk",
		"no plan yet",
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
		"\u5f88\u4e71",
		"\u4e71\u6389",
		"\u4e0d\u77e5\u9053\u5148\u505a\u54ea\u4e2a",
		"\u4e0d\u77e5\u9053\u5148\u52a8\u54ea\u4e2a",
		"where to start",
		"what to do first",
		"too many things",
	})
}

func prefersNoPlanYetInput(input string) bool {
	text := strings.TrimSpace(input)
	if text == "" {
		return false
	}
	return containsAny(text, []string{
		"\u8fd8\u4e0d\u60f3\u52a0\u8fdb\u8ba1\u5212",
		"\u5148\u522b\u52a0\u8fdb\u8ba1\u5212",
		"\u5148\u522b\u6574\u7406\u8fdb\u8ba1\u5212",
		"\u4e0d\u7528\u73b0\u5728\u7ed9\u6211\u8ba1\u5212",
		"\u5148\u542c\u6211\u8bf4\u5b8c",
		"no plan yet",
		"not ready to plan",
	})
}

func hasExplicitOrganizeInvite(input string) bool {
	text := strings.TrimSpace(input)
	if text == "" {
		return false
	}
	return containsAny(text, []string{
		"\u5e2e\u6211\u7406\u4e00\u4e0b",
		"\u5e2e\u6211\u6574\u7406",
		"\u5e2e\u6211\u62c6\u4e00\u4e0b",
		"\u4e00\u8d77\u60f3\u4e0b\u4e00\u6b65",
		"\u600e\u4e48\u5f00\u59cb",
		"\u7406\u6210\u4e24\u6b65",
		"\u62c6\u6210\u4e24\u6b65",
		"\u7b2c\u4e00\u6b65",
		"organize this",
		"break this down",
		"first step",
	})
}
