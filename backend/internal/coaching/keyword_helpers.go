package coaching

import "strings"

func containsAny(text string, keywords []string) bool {
	for _, keyword := range keywords {
		if strings.Contains(text, keyword) {
			return true
		}
	}
	return false
}

func avoidanceKeywords() []string {
	return []string{
		"不想",
		"拖延",
		"等会",
		"刷手机",
		"摆烂",
		"躺平",
		"先刷手机",
		"晚点再做",
		"一会再做",
		"先放一会",
		"先不做",
		"拖一拖",
	}
}

func recoveryKeywords() []string {
	return []string{
		"崩溃",
		"太累",
		"做不动",
		"卡住",
		"顶不住",
		"没力气",
		"不想动",
		"扛不住",
	}
}
