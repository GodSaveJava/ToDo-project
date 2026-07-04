package coaching

import "strings"

type taskDomainRule struct {
	name     string
	keywords []string
}

var allTaskDomainRules = []taskDomainRule{
	{name: "homework", keywords: []string{"作业", "考试", "刷题", "做题", "写作业"}},
	{name: "report", keywords: []string{"报告", "文档", "文章", "论文", "总结", "方案"}},
	{name: "ppt", keywords: []string{"ppt", "slides", "汇报", "演示"}},
	{name: "email", keywords: []string{"message", "email", "邮件", "邮箱", "回复"}},
	{name: "contact", keywords: []string{"消息", "联系", "问清楚", "确认要求"}},
	{name: "resume", keywords: []string{"简历", "求职", "面试", "申请"}},
	{name: "organize", keywords: []string{"整理", "收拾", "打扫", "归档"}},
}

var focusedTaskDomainRules = []taskDomainRule{
	{name: "email", keywords: []string{"message", "email", "邮件", "邮箱", "回复"}},
	{name: "contact", keywords: []string{"消息", "联系", "问清楚", "确认要求"}},
}

func resolvePrimaryDomain(input string, fallback string) string {
	if focus := extractPriorityFocusText(input); focus != "" {
		if domain := detectFocusedTaskDomain(focus); domain != "" {
			return domain
		}
	}
	if domain := detectTaskDomain(fallback); domain != "" {
		return domain
	}
	return detectTaskDomain(input + " " + fallback)
}

func resolveSuggestionContext(input string, mainline string) suggestionContext {
	return suggestionContext{
		Domain: resolveTaskDomain(input, mainline),
	}
}

func resolveTaskDomain(input string, hint string) string {
	if hasMixedTaskDomainsWithoutPriority(input) {
		return ""
	}
	if focus := extractPriorityFocusText(input); focus != "" {
		if domain := detectFocusedTaskDomain(focus + " " + hint); domain != "" {
			return domain
		}
	}
	if domain := detectTaskDomain(hint); domain != "" {
		return domain
	}
	return detectTaskDomain(input + " " + hint)
}

func detectFocusedTaskDomain(text string) string {
	if domain := detectDomainFromRules(text, focusedTaskDomainRules); domain != "" {
		return domain
	}
	return detectTaskDomain(text)
}

func detectTaskDomain(text string) string {
	return detectDomainFromRules(text, allTaskDomainRules)
}

func detectDomainFromRules(text string, rules []taskDomainRule) string {
	lower := strings.ToLower(strings.TrimSpace(text))
	if lower == "" {
		return ""
	}
	for _, rule := range rules {
		if containsAny(lower, rule.keywords) {
			return rule.name
		}
	}
	return ""
}

func hasMixedTaskDomainsWithoutPriority(input string) bool {
	if extractPriorityFocusText(input) != "" {
		return false
	}
	domains := collectTaskDomains(input)
	if len(domains) <= 1 {
		return false
	}
	families := make(map[string]struct{}, len(domains))
	for _, domain := range domains {
		family := taskDomainFamily(domain)
		if family == "" {
			family = domain
		}
		families[family] = struct{}{}
	}
	return len(families) > 1
}

func collectTaskDomains(text string) []string {
	return collectDomainsFromRules(text, allTaskDomainRules)
}

func collectDomainsFromRules(text string, rules []taskDomainRule) []string {
	lower := strings.ToLower(strings.TrimSpace(text))
	if lower == "" {
		return nil
	}

	domains := make([]string, 0, len(rules))
	for _, rule := range rules {
		if containsAny(lower, rule.keywords) {
			domains = append(domains, rule.name)
		}
	}
	return domains
}

func taskDomainFamily(domain string) string {
	switch domain {
	case "email", "contact":
		return "communication"
	default:
		return domain
	}
}

func extractPriorityFocusText(input string) string {
	text := strings.TrimSpace(input)
	if text == "" {
		return ""
	}

	cutFocus := func(raw string) string {
		focus := strings.TrimSpace(raw)
		focus = strings.TrimLeft(focus, "，。 ,")
		for _, sep := range []string{
			"，但",
			"，然后",
			"，还要",
			"。",
			"，",
			".",
			"!",
		} {
			if end := strings.Index(focus, sep); end >= 0 {
				focus = strings.TrimSpace(focus[:end])
				break
			}
		}
		return focus
	}

	for _, marker := range []string{
		"最急的是",
		"最重要的是",
		"先处理的是",
		"先做的是",
		"先回的是",
		"先搞的是",
	} {
		if idx := strings.Index(text, marker); idx >= 0 {
			return cutFocus(text[idx+len(marker):])
		}
	}

	for _, marker := range []string{
		"其实更想先",
		"但其实更想先",
		"但更想先",
		"更想先",
		"其实最想先",
		"最想先",
		"卡在要不要先",
		"卡在先",
		"我其实卡在",
		"其实卡在",
		"我现在卡在",
		"更怕的是",
		"其实更怕的是",
	} {
		if idx := strings.Index(text, marker); idx >= 0 {
			return cutFocus(text[idx+len(marker):])
		}
	}
	return ""
}

// resolveFinalFocusGoal picks the authoritative goal for the analyze result.
// The reply's goal takes priority because it is inferred from the full
// suggestion set (including LLM output), which is a richer context than
// the raw input alone.
func resolveFinalFocusGoal(input string, suggestions []TaskSuggestion, reply *AnalyzeReply) string {
	if reply != nil && strings.TrimSpace(reply.Goal) != "" {
		return strings.TrimSpace(reply.Goal)
	}
	return inferCurrentGoal(input, suggestions)
}
