package coaching

import "strings"

func sanitizeSuggestions(items []llmSuggestion, input string) []TaskSuggestion {
	if len(items) == 0 {
		return nil
	}
	if hasMixedTaskDomainsWithoutPriority(input) && extractPriorityFocusText(input) == "" {
		return []TaskSuggestion{
			{Title: "确定先推进哪一部分", Kind: "mainline"},
			{Title: "写下现在最急的1件事", Kind: "mainline"},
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
			if len(baits) < 2 && isStarterLikeBait(title) {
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
	mainlines = mergeMainlineSuggestions(
		mainlines,
		deriveSupportMainlines(input, ctx.Domain),
	)

	baits = filterRedundantBaitSuggestions(
		mainlines,
		mergeBaitSuggestions(baits, deriveBaitSuggestions(input, ctx.Domain)),
	)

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

func mergeBaitSuggestions(existing []TaskSuggestion, derived []TaskSuggestion) []TaskSuggestion {
	results := make([]TaskSuggestion, 0, 2)
	seen := map[string]struct{}{}

	appendList := func(items []TaskSuggestion) {
		for _, item := range items {
			key := strings.ToLower(strings.Join(strings.Fields(item.Title), ""))
			if key == "" {
				continue
			}
			if _, ok := seen[key]; ok {
				continue
			}
			seen[key] = struct{}{}
			results = append(results, item)
			if len(results) >= 2 {
				return
			}
		}
	}

	appendList(existing)
	if len(results) < 2 {
		appendList(derived)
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
		if family == "" {
			continue
		}
		mainlineFamilies[family] = struct{}{}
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
	case containsAny(lower, []string{"首页标题"}):
		return "ppt_title"
	case containsAny(lower, []string{"小标题"}):
		return "ppt_outline"
	case containsAny(lower, []string{"改标题"}):
		return "resume_title"
	case containsAny(lower, []string{"核心问题"}):
		return "report_core_question"
	case containsAny(lower, []string{"要点"}):
		return "report_points"
	case containsAny(lower, []string{"文档"}):
		return "report_title"
	case containsAny(lower, []string{"ppt"}):
		return "ppt_structure"
	case containsAny(lower, []string{"草稿", "主题"}):
		return "email_draft"
	case containsAny(lower, []string{"回复的", "要回复"}):
		return "email_points"
	case containsAny(lower, []string{"邮件"}):
		return "email_goal"
	case containsAny(lower, []string{"对话框", "第一句"}):
		return "contact_starter"
	case containsAny(lower, []string{"最想问的", "传达", "确认"}):
		return "contact_support"
	case containsAny(lower, []string{"消息", "联系", "问清楚"}):
		return "contact_goal"
	case containsAny(lower, []string{"经历关键词"}):
		return "resume_keywords"
	case containsAny(lower, []string{"简历"}):
		return "resume_goal"
	case containsAny(lower, []string{"小区域"}):
		return "organize_zone"
	case containsAny(lower, []string{"杂物"}):
		return "organize_discard"
	case containsAny(lower, []string{"整理"}):
		return "organize_goal"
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
	title = strings.Trim(title, "-•：:")
	title = strings.TrimSpace(title)
	for _, prefix := range []string{
		"建议：", "步骤：", "主线：", "任务：", "诱饵：", "恢复：",
		"下一步：", "可以先：", "先做：", "目标：", "重点：", "计划：",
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
	case containsAny(lower, []string{"报告", "论文", "文章", "文档", "作业", "方案", "总结"}):
		return "确定这份内容最想回答的核心问题"
	case containsAny(lower, []string{"ppt", "汇报", "slides"}):
		return "确定PPT要讲的3个部分"
	case containsAny(lower, []string{"邮件", "回信", "message", "email"}):
		return "确定这封邮件最需要回复的2点"
	case containsAny(lower, []string{"整理", "收拾", "杂物", "桌面"}):
		return "确定先整理哪一小块"
	default:
		return "确定先推进哪一部分"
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
	if containsAny(lowerTitle, []string{"休息", "喝水", "喝一口水", "呼吸", "散步", "walk", "break", "恢复"}) {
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
		"不知道怎么开始", "不知道从哪开始", "无从下手", "没头绪", "不知道第一步", "不知道先做什么", "不知道先动哪个",
		"don't know how to start", "where to start", "how to start",
	}) {
		return true
	}
	if lowerInput != "" && (strings.Contains(lowerInput, lowerTitle) || strings.Contains(lowerTitle, lowerInput)) {
		return true
	}
	return false
}

func derivePrimaryMainline(input string, fallback string) string {
	if hasMixedTaskDomainsWithoutPriority(input) {
		return "确定先推进哪一部分"
	}
	domain := resolvePrimaryDomain(input, fallback)
	switch domain {
	case "report":
		return "确定这份内容最想回答的核心问题"
	case "ppt":
		return "确定PPT要讲的3个部分"
	case "email":
		return "确定这封邮件最需要回复的2点"
	case "contact":
		return "确定这次最想问清楚的1件事"
	case "resume":
		return "确定这份简历最该先改的1个部分"
	case "organize":
		return "确定先整理哪一小块"
	default:
		return "确定先推进哪一部分"
	}
}

func deriveSupportMainlines(input string, domain string) []TaskSuggestion {
	if hasMixedTaskDomainsWithoutPriority(input) {
		return []TaskSuggestion{
			{Title: "写下现在最急的1件事", Kind: "mainline"},
		}
	}
	titles := make([]string, 0, 2)
	if hasPerfectionismResistance(input) {
		switch domain {
		case "report":
			titles = append(titles, "先写1句不求完整的大意")
		case "ppt":
			titles = append(titles, "先写1句不求完整的汇报大意")
		case "email":
			titles = append(titles, "先写1句最普通的回复大意")
		case "contact":
			titles = append(titles, "先写1句最普通的问法")
		case "resume":
			titles = append(titles, "先改1行最不容易出错的内容")
		}
	}
	switch domain {
	case "report":
		titles = append(titles, "列出2个你已经知道的要点")
	case "ppt":
		titles = append(titles, "写下这次汇报最想让人记住的1句话")
	case "email":
		titles = append(titles, "写下这封邮件最想传达的1句结论")
	case "contact":
		titles = append(titles, "写下这次最想问的1个问题")
	case "resume":
		titles = append(titles, "列出2段最相关的经历关键词")
	case "organize":
		titles = append(titles, "挑出一类最容易先处理的东西")
	}

	results := make([]TaskSuggestion, 0, len(titles))
	for _, title := range titles {
		normalized := strings.TrimSpace(title)
		if normalized == "" {
			continue
		}
		results = append(results, TaskSuggestion{Title: normalized, Kind: "mainline"})
	}
	return results
}

func hasPerfectionismResistance(input string) bool {
	lower := strings.ToLower(strings.TrimSpace(input))
	if lower == "" {
		return false
	}
	return containsAny(lower, []string{
		"怕做不好",
		"怕写不好",
		"怕弄不好",
		"怕做出来很烂",
		"怕写出来很烂",
		"做出来很烂",
		"写出来很烂",
		"怕太烂",
		"怕很差",
		"怕问得很蠢",
		"怕显得自己很蠢",
		"不敢发",
		"不敢问",
		"怕说错",
		"怕不够好",
		"完美",
	})
}

func mergeMainlineSuggestions(existing []TaskSuggestion, extras []TaskSuggestion) []TaskSuggestion {
	if len(extras) == 0 {
		return existing
	}

	seen := make(map[string]struct{}, len(existing))
	for _, item := range existing {
		key := strings.ToLower(strings.TrimSpace(item.Kind + "::" + item.Title))
		if key == "" {
			continue
		}
		seen[key] = struct{}{}
	}

	for _, item := range extras {
		if strings.TrimSpace(item.Title) == "" {
			continue
		}
		key := strings.ToLower(strings.TrimSpace(item.Kind + "::" + item.Title))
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
	baits := filterRedundantBaitSuggestions(results, deriveBaitSuggestions(input, ctx.Domain))
	if len(baits) > 0 {
		results = append(results, baits[0])
	}
	results = mergeMainlineSuggestions(results, deriveSupportMainlines(input, ctx.Domain))
	if len(baits) > 1 {
		results = append(results, baits[1:]...)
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
	if strings.Contains(strings.ToLower(input), strings.ToLower(normalized)) || containsAny(strings.ToLower(normalized), []string{"不知道怎么开始", "不知道从哪开始", "无从下手", "没头绪", "不知道第一步"}) {
		return derivePrimaryMainline(input, normalized)
	}
	return normalized
}

func isValidBaitTitle(text string) bool {
	lower := strings.ToLower(text)
	if containsAny(lower, []string{"刷视频", "玩一会", "奖励自己", "躺平", "先休息", "放松一下", "娱乐一下", "出去逛逛"}) {
		return false
	}
	if containsAny(lower, []string{"整份报告", "整个ppt", "完整简历", "全部做完"}) {
		return false
	}
	return true
}

func isOversizedOutcomeTitle(text string) bool {
	lower := strings.ToLower(text)
	return containsAny(lower, []string{"完成", "做完", "写完", "整理完", "搞定", "全部", "整个", "最后", "交付"})
}

func isUsefulSuggestion(title string, kind string) bool {
	lower := strings.ToLower(title)
	if kind != "recovery" && containsAny(lower, []string{"保持积极", "不要焦虑", "慢慢来", "你可以的", "奖励自己", "先休息一下", "坚持住", "别拖着", "放轻松"}) {
		return false
	}
	return true
}

func isStarterLikeBait(title string) bool {
	lower := strings.ToLower(title)
	if !isValidBaitTitle(lower) {
		return false
	}
	return containsAny(lower, []string{"打开", "新建", "写标题", "写个标题", "列出", "列", "找出", "找到", "先看", "先写", "先把", "先列", "先整理", "先确认", "先清", "先丢", "pick one", "open", "outline", "draft"})
}

func deriveBaitSuggestions(input string, domain string) []TaskSuggestion {
	if hasMixedTaskDomainsWithoutPriority(input) || !hasComplexProjectSignal(input, domain) {
		return nil
	}
	switch domain {
	case "report":
		return []TaskSuggestion{{Title: "打开文档写标题", Kind: "bait"}}
	case "ppt":
		return []TaskSuggestion{{Title: "打开PPT写首页标题", Kind: "bait"}}
	case "email":
		return []TaskSuggestion{{Title: "打开草稿写主题", Kind: "bait"}}
	case "contact":
		return []TaskSuggestion{{Title: "打开对话框写第一句", Kind: "bait"}}
	case "organize":
		return []TaskSuggestion{{Title: "先清出一个小区域", Kind: "bait"}}
	case "resume":
		return []TaskSuggestion{{Title: "打开文件改标题", Kind: "bait"}}
	default:
		return nil
	}
}

func hasComplexProjectSignal(input string, mainline string) bool {
	lower := strings.ToLower(strings.TrimSpace(input + " " + mainline))
	if len([]rune(lower)) >= 18 {
		return true
	}
	return containsAny(lower, []string{"项目", "报告", "论文", "作业", "方案", "计划", "ppt", "汇报", "简历", "申请", "复盘", "策划", "整理", "总结", "文档"})
}
