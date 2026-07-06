package coaching

import "strings"

type taskDomainRule struct {
	name     string
	keywords []string
}

var allTaskDomainRules = []taskDomainRule{
	{name: "homework", keywords: []string{"\u4f5c\u4e1a", "\u8003\u8bd5", "\u5237\u9898", "\u6570\u5b66", "homework", "exam"}},
	{name: "report", keywords: []string{"\u62a5\u544a", "\u6587\u6863", "\u6587\u7ae0", "\u8bba\u6587", "\u603b\u7ed3", "\u65b9\u6848", "report", "document"}},
	{name: "ppt", keywords: []string{"ppt", "slides", "\u6c47\u62a5", "\u6f14\u793a", "presentation"}},
	{name: "email", keywords: []string{"message", "email", "\u90ae\u4ef6", "\u90ae\u7bb1", "\u56de\u590d"}},
	{name: "contact", keywords: []string{"\u6d88\u606f", "\u8054\u7cfb", "\u95ee\u6e05\u695a", "\u786e\u8ba4\u8981\u6c42", "\u8001\u5e08", "\u540c\u4e8b", "contact"}},
	{name: "resume", keywords: []string{"\u7b80\u5386", "\u6c42\u804c", "\u9762\u8bd5", "\u7533\u8bf7", "resume"}},
	{name: "organize", keywords: []string{"\u6574\u7406", "\u6536\u62fe", "\u6253\u626b", "\u5f52\u6863", "organize"}},
}

var focusedTaskDomainRules = []taskDomainRule{
	{name: "email", keywords: []string{"message", "email", "\u90ae\u4ef6", "\u90ae\u7bb1", "\u56de\u590d"}},
	{name: "contact", keywords: []string{"\u6d88\u606f", "\u8054\u7cfb", "\u95ee\u6e05\u695a", "\u786e\u8ba4\u8981\u6c42", "\u8001\u5e08", "\u540c\u4e8b", "contact"}},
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
	return suggestionContext{Domain: resolveTaskDomain(input, mainline)}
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
		focus = strings.TrimLeft(focus, ",. !")
		for _, sep := range []string{", but", ", then", ".", "!"} {
			if end := strings.Index(strings.ToLower(focus), sep); end >= 0 {
				focus = strings.TrimSpace(focus[:end])
				break
			}
		}
		return focus
	}
	for _, marker := range []string{
		"\u6700\u6025\u7684\u662f",
		"\u6700\u91cd\u8981\u7684\u662f",
		"\u5148\u5904\u7406\u7684\u662f",
		"\u5148\u505a\u7684\u662f",
		"priority is",
		"first is",
		"actually need to",
		"stuck on",
	} {
		if idx := strings.Index(strings.ToLower(text), strings.ToLower(marker)); idx >= 0 {
			return cutFocus(text[idx+len(marker):])
		}
	}
	for _, marker := range []string{
		"\u5176\u5b9e\u66f4\u60f3\u5148",
		"\u66f4\u60f3\u5148",
		"\u6700\u60f3\u5148",
		"\u5361\u5728",
		"\u66f4\u6015\u7684\u662f",
	} {
		if idx := strings.Index(text, marker); idx >= 0 {
			return cutFocus(text[idx+len(marker):])
		}
	}
	return ""
}

func resolveFinalFocusGoal(input string, suggestions []TaskSuggestion, reply *AnalyzeReply) string {
	if reply != nil && strings.TrimSpace(reply.Goal) != "" {
		return strings.TrimSpace(reply.Goal)
	}
	return inferCurrentGoal(input, suggestions)
}
