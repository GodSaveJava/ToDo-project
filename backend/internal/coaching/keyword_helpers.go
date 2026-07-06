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
		"\u4e0d\u60f3",       // do not want to
		"\u62d6\u5ef6",       // procrastinate
		"\u7b49\u4f1a",       // later
		"\u5237\u624b\u673a", // scroll phone
		"\u6446\u70c2",       // give up
		"\u8eba\u5e73",       // lie flat
		"\u665a\u70b9\u518d\u505a",
		"\u4e00\u4f1a\u518d\u505a",
		"\u5148\u4e0d\u505a",
		"avoid",
		"later",
		"procrastinate",
	}
}

func recoveryKeywords() []string {
	return []string{
		"\u5d29\u6e83", // collapse
		"\u592a\u7d2f", // too tired
		"\u5361\u4f4f", // stuck
		"\u6ca1\u529b\u6c14",
		"\u4e0d\u60f3\u52a8",
		"overwhelmed",
		"exhausted",
		"stuck",
	}
}
