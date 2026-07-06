package coaching

import "strings"

func sanitizeSuggestions(items []llmSuggestion, input string) []TaskSuggestion {
	if len(items) == 0 {
		return nil
	}
	if hasMixedTaskDomainsWithoutPriority(input) && extractPriorityFocusText(input) == "" {
		return []TaskSuggestion{
			{Title: "Choose the first area to move", Kind: "mainline"},
			{Title: "Write the one most urgent thing", Kind: "mainline"},
		}
	}

	mainlines := make([]TaskSuggestion, 0, len(items))
	baits := make([]TaskSuggestion, 0, 2)
	recoveries := make([]TaskSuggestion, 0, 1)
	seen := make(map[string]struct{}, len(items))

	for _, item := range items {
		title := normalizeSuggestionTitle(item.Title)
		if title == "" {
			continue
		}
		key := strings.ToLower(strings.Join(strings.Fields(title), ""))
		if _, ok := seen[key]; ok {
			continue
		}
		seen[key] = struct{}{}

		kind := normalizeSuggestionKind(item.Kind, title)
		if !isUsefulSuggestion(title, kind) {
			continue
		}
		switch kind {
		case "recovery":
			if len(recoveries) == 0 {
				recoveries = append(recoveries, TaskSuggestion{Title: title, Kind: kind})
			}
		case "bait":
			if len(baits) < 2 && isLLMBaitAcceptable(title) {
				baits = append(baits, TaskSuggestion{Title: title, Kind: kind})
				continue
			}
			mainlines = append(mainlines, TaskSuggestion{
				Title: refineMainlineTitle(title, input),
				Kind:  "mainline",
			})
		default:
			mainlines = append(mainlines, TaskSuggestion{
				Title: refineMainlineTitle(title, input),
				Kind:  "mainline",
			})
		}
	}

	if len(mainlines) == 0 && len(baits) > 0 {
		first := baits[0]
		mainlines = append(mainlines, TaskSuggestion{Title: first.Title, Kind: "mainline"})
		baits = baits[1:]
	}
	if len(mainlines) == 0 {
		return nil
	}

	ctx := resolveSuggestionContext(input, mainlines[0].Title)
	baits = filterRedundantBaitSuggestions(mainlines, baits)

	if shouldDeriveSupportMainlines(mainlines) {
		mainlines = mergeMainlineSuggestions(mainlines, deriveSupportMainlines(input, ctx.Domain))
	}

	results := make([]TaskSuggestion, 0, 6)
	results = append(results, mainlines[0])
	if len(baits) > 0 {
		results = append(results, baits[0])
		baits = baits[1:]
	}
	for _, item := range mainlines[1:] {
		results = append(results, item)
		if len(baits) > 0 {
			results = append(results, baits[0])
			baits = baits[1:]
		}
		if len(results) >= 6 {
			return results[:6]
		}
	}
	for len(baits) > 0 && len(results) < 6 {
		results = append(results, baits[0])
		baits = baits[1:]
	}
	if len(recoveries) > 0 && len(results) < 6 {
		results = append(results, recoveries[0])
	}
	return results
}

func filterRedundantBaitSuggestions(mainlines []TaskSuggestion, baits []TaskSuggestion) []TaskSuggestion {
	if len(baits) == 0 || len(mainlines) == 0 {
		return baits
	}
	mainlineFamilies := make(map[string]struct{}, len(mainlines))
	for _, item := range mainlines {
		family := suggestionSemanticFamily(item.Title)
		if family != "" {
			mainlineFamilies[family] = struct{}{}
		}
	}
	filtered := make([]TaskSuggestion, 0, len(baits))
	seenFamilies := make(map[string]struct{}, len(baits))
	for _, item := range baits {
		family := suggestionSemanticFamily(item.Title)
		if family != "" {
			if _, ok := mainlineFamilies[family]; ok {
				continue
			}
			if _, ok := seenFamilies[family]; ok {
				continue
			}
			seenFamilies[family] = struct{}{}
		}
		filtered = append(filtered, item)
	}
	return filtered
}

func suggestionSemanticFamily(title string) string {
	lower := strings.ToLower(strings.TrimSpace(title))
	switch {
	case containsAny(lower, []string{"ppt", "slide", "presentation"}):
		return "ppt_structure"
	case containsAny(lower, []string{"resume", "\u7b80\u5386"}):
		return "resume_goal"
	case containsAny(lower, []string{"report", "document", "\u62a5\u544a", "\u6587\u6863"}):
		return "report_work"
	case containsAny(lower, []string{"email", "message", "\u90ae\u4ef6"}):
		return "email_work"
	case containsAny(lower, []string{"contact", "\u8054\u7cfb", "\u6d88\u606f", "\u786e\u8ba4"}):
		return "contact_work"
	case containsAny(lower, []string{"organize", "\u6574\u7406", "\u6536\u62fe"}):
		return "organize_work"
	default:
		return ""
	}
}

func normalizeSuggestionTitle(raw string) string {
	title := strings.TrimSpace(raw)
	if title == "" {
		return ""
	}
	title = strings.Join(strings.Fields(title), " ")
	title = strings.Trim(title, "-*: ")
	title = strings.TrimSpace(title)
	for _, prefix := range []string{
		"suggestion:", "step:", "task:", "next:", "mainline:", "bait:", "recovery:",
		"\u5efa\u8bae\uff1a", "\u6b65\u9aa4\uff1a", "\u4efb\u52a1\uff1a", "\u4e0b\u4e00\u6b65\uff1a",
	} {
		title = strings.TrimSpace(strings.TrimPrefix(title, prefix))
	}
	if title == "" {
		return ""
	}
	runes := []rune(title)
	if len(runes) > 28 {
		title = string(runes[:28])
	}
	return strings.TrimSpace(title)
}

func normalizeMainlineTitle(title string, input string) string {
	normalized := strings.TrimSpace(title)
	if normalized == "" {
		return normalized
	}
	if !isOversizedOutcomeTitle(normalized) || !hasComplexProjectSignal(input, normalized) {
		return normalized
	}

	lower := strings.ToLower(input + " " + normalized)
	switch {
	case containsAny(lower, []string{"report", "document", "\u62a5\u544a", "\u6587\u6863", "\u8bba\u6587"}):
		return "Pick the core question to answer"
	case containsAny(lower, []string{"ppt", "slides", "presentation", "\u6c47\u62a5"}):
		return "Pick one PPT section to draft"
	case containsAny(lower, []string{"email", "message", "\u90ae\u4ef6"}):
		return "Pick the two points to reply to"
	case containsAny(lower, []string{"organize", "\u6574\u7406", "\u6536\u62fe"}):
		return "Pick one small area to organize"
	default:
		return "Choose the first area to move"
	}
}

func normalizeSuggestionKind(raw string, title string) string {
	kind := strings.ToLower(strings.TrimSpace(raw))
	switch kind {
	case "mainline", "bait", "recovery":
	default:
		kind = "mainline"
	}
	lowerTitle := strings.ToLower(title)
	if containsAny(lowerTitle, []string{"rest", "water", "breathe", "walk", "break", "\u4f11\u606f", "\u559d\u6c34", "\u547c\u5438"}) {
		return "recovery"
	}
	if kind == "bait" && !isValidBaitTitle(lowerTitle) {
		return "mainline"
	}
	return kind
}

func shouldRewriteMainlineTitle(title string, input string) bool {
	lowerTitle := strings.ToLower(strings.TrimSpace(title))
	lowerInput := strings.ToLower(strings.TrimSpace(input))
	if lowerTitle == "" {
		return false
	}
	if priorityFocus := extractPriorityFocusText(input); priorityFocus != "" {
		priorityDomain := detectTaskDomain(priorityFocus)
		currentDomain := detectTaskDomain(title)
		if priorityDomain != "" && currentDomain != "" && priorityDomain != currentDomain {
			return true
		}
	}
	if !hasComplexProjectSignal(input, title) {
		return false
	}
	if containsAny(lowerTitle, []string{
		"don't know how to start", "where to start", "how to start",
		"\u4e0d\u77e5\u9053\u600e\u4e48\u5f00\u59cb",
		"\u65e0\u4ece\u4e0b\u624b",
	}) {
		return true
	}
	return lowerInput != "" && (strings.Contains(lowerInput, lowerTitle) || strings.Contains(lowerTitle, lowerInput))
}

func derivePrimaryMainline(input string, fallback string) string {
	if hasMixedTaskDomainsWithoutPriority(input) {
		return "Choose the first area to move"
	}
	switch resolvePrimaryDomain(input, fallback) {
	case "homework":
		return "Choose which assignment to start"
	case "report":
		return "Pick the core question to answer"
	case "ppt":
		return "Pick one PPT section to draft"
	case "email":
		return "Pick the two points to reply to"
	case "contact":
		return "Write the one thing to ask clearly"
	case "resume":
		return "Pick one resume section to improve"
	case "organize":
		return "Pick one small area to organize"
	default:
		return "Choose the first area to move"
	}
}

func deriveSupportMainlines(input string, domain string) []TaskSuggestion {
	if hasMixedTaskDomainsWithoutPriority(input) {
		return []TaskSuggestion{{Title: "Write the one most urgent thing", Kind: "mainline"}}
	}
	titles := make([]string, 0, 2)
	if hasPerfectionismResistance(input) {
		switch domain {
		case "homework":
			titles = append(titles, "Open the assignment and view only question one")
		case "report":
			titles = append(titles, "Write one rough sentence")
		case "ppt":
			titles = append(titles, "Write one rough presentation sentence")
		case "email":
			titles = append(titles, "Write one plain reply sentence")
		case "contact":
			titles = append(titles, "Write one plain question")
		case "resume":
			titles = append(titles, "Edit one low-risk resume line")
		}
	}
	switch domain {
	case "homework":
		titles = append(titles, "Pick one assignment to open")
	case "report":
		if !isHomeworkLikeContext(input, "") {
			titles = append(titles, "List two points you already know")
		}
	case "ppt":
		titles = append(titles, "Write the one sentence people should remember")
	case "email":
		titles = append(titles, "Write the one conclusion to send")
	case "contact":
		titles = append(titles, "Write the one question to ask")
	case "resume":
		titles = append(titles, "List two relevant experience keywords")
	case "organize":
		titles = append(titles, "Pick the easiest category to handle")
	}

	results := make([]TaskSuggestion, 0, len(titles))
	for _, title := range titles {
		if strings.TrimSpace(title) != "" {
			results = append(results, TaskSuggestion{Title: title, Kind: "mainline"})
		}
	}
	return results
}

func hasPerfectionismResistance(input string) bool {
	lower := strings.ToLower(strings.TrimSpace(input))
	return containsAny(lower, []string{
		"perfect", "not good enough", "afraid", "worried",
		"\u6015\u505a\u4e0d\u597d",
		"\u6015\u5199\u4e0d\u597d",
		"\u5b8c\u7f8e",
	})
}

func mergeMainlineSuggestions(existing []TaskSuggestion, extras []TaskSuggestion) []TaskSuggestion {
	if len(extras) == 0 {
		return existing
	}
	seen := make(map[string]struct{}, len(existing))
	for _, item := range existing {
		key := strings.ToLower(strings.TrimSpace(item.Kind + "::" + item.Title))
		if key != "" {
			seen[key] = struct{}{}
		}
	}
	for _, item := range extras {
		key := strings.ToLower(strings.TrimSpace(item.Kind + "::" + item.Title))
		if key == "" {
			continue
		}
		if _, ok := seen[key]; ok {
			continue
		}
		existing = append(existing, item)
		seen[key] = struct{}{}
	}
	return existing
}

func classifySuggestions(steps []string, input string) []TaskSuggestion {
	if len(steps) == 0 {
		return nil
	}
	mainline := refineMainlineTitle(steps[0], input)
	if mainline == "" {
		mainline = derivePrimaryMainline(input, strings.TrimSpace(steps[0]))
	}
	results := []TaskSuggestion{{Title: mainline, Kind: "mainline"}}
	ctx := resolveSuggestionContext(input, mainline)
	if shouldDeriveSupportMainlines(results) {
		results = mergeMainlineSuggestions(results, deriveSupportMainlines(input, ctx.Domain))
	}
	if len(results) > 6 {
		results = results[:6]
	}
	return results
}

func refineMainlineTitle(title string, input string) string {
	normalized := strings.TrimSpace(normalizeMainlineTitle(normalizeSuggestionTitle(title), input))
	if normalized == "" {
		return normalized
	}
	if shouldRewriteMainlineTitle(normalized, input) {
		return derivePrimaryMainline(input, normalized)
	}
	return normalized
}

func isValidBaitTitle(text string) bool {
	lower := strings.ToLower(text)
	if containsAny(lower, []string{"watch videos", "play", "reward", "rest first", "\u5237\u89c6\u9891", "\u4f11\u606f", "\u653e\u677e"}) {
		return false
	}
	if containsAny(lower, []string{"whole report", "entire ppt", "all done", "\u6574\u4efd\u62a5\u544a", "\u5168\u90e8\u505a\u5b8c"}) {
		return false
	}
	return true
}

func isOversizedOutcomeTitle(text string) bool {
	lower := strings.ToLower(text)
	return containsAny(lower, []string{"finish", "complete", "all", "entire", "\u5b8c\u6210", "\u505a\u5b8c", "\u5199\u5b8c", "\u5168\u90e8", "\u6574\u4e2a"})
}

func isUsefulSuggestion(title string, kind string) bool {
	lower := strings.ToLower(title)
	if kind != "recovery" && containsAny(lower, []string{"stay positive", "don't worry", "you can do it", "\u4fdd\u6301\u79ef\u6781", "\u4e0d\u8981\u7126\u8651"}) {
		return false
	}
	return true
}

func isLLMBaitAcceptable(title string) bool {
	if !isValidBaitTitle(title) || isOversizedOutcomeTitle(title) {
		return false
	}
	return isUsefulSuggestion(title, "bait")
}

func shouldDeriveSupportMainlines(items []TaskSuggestion) bool {
	return countMainlineSuggestions(items) < 2
}

func countMainlineSuggestions(items []TaskSuggestion) int {
	count := 0
	for _, item := range items {
		if item.Kind == "mainline" {
			count++
		}
	}
	return count
}

func isHomeworkLikeContext(input, hint string) bool {
	lower := strings.ToLower(strings.TrimSpace(input + " " + hint))
	hasHomework := containsAny(lower, []string{"homework", "assignment", "exam", "\u4f5c\u4e1a", "\u8003\u8bd5", "\u6570\u5b66"})
	hasWritingProject := containsAny(lower, []string{"report", "document", "presentation", "\u62a5\u544a", "\u6587\u6863", "\u8bba\u6587", "\u6c47\u62a5"})
	return hasHomework && !hasWritingProject
}

func hasComplexProjectSignal(input string, mainline string) bool {
	lower := strings.ToLower(strings.TrimSpace(input + " " + mainline))
	if len([]rune(lower)) >= 18 {
		return true
	}
	return containsAny(lower, []string{
		"project", "report", "document", "plan", "ppt", "resume", "organize",
		"\u9879\u76ee", "\u62a5\u544a", "\u8bba\u6587", "\u4f5c\u4e1a", "\u65b9\u6848", "\u8ba1\u5212", "\u6c47\u62a5", "\u7b80\u5386", "\u6574\u7406", "\u6587\u6863",
	})
}
