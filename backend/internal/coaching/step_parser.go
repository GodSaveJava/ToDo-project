package coaching

import (
	"regexp"
	"strings"
)

var (
	stepLeadPattern   = regexp.MustCompile(`(?i)(?:^|\n|\r)(?:step\s*[0-9]+|第\s*[0-9一二三四五六七八九十]+\s*[步骤项件]?|[0-9]+[.)、])\s*([^\n，。！？]+)`)
	stepSplitPattern  = regexp.MustCompile(`(?i)(?:\r?\n+|[，。！？]|\band then\b|then|and|，然后|然后|并且|接着)`)
	stepPrefixPattern = regexp.MustCompile(`(?i)^(?:第\s*[0-9一二三四五六七八九十]+\s*[步骤项件]?|step\s*[0-9]+|[0-9]+[.)、])\s*`)
	stepIntroPattern  = regexp.MustCompile(`(?i)^(?:先做这一步|我们可以先从这几步开始|可以先这样开始)\s*[:：]?\s*`)
	stepLeadingFirst  = regexp.MustCompile(`^先\s*`)
)

func extractSteps(text string) []string {
	clean := strings.TrimSpace(text)
	if clean == "" {
		return nil
	}
	normalized := strings.ReplaceAll(clean, "\r\n", "\n")

	byStep := stepLeadPattern.FindAllStringSubmatch(normalized, -1)
	if len(byStep) >= 2 {
		out := make([]string, 0, len(byStep))
		for _, m := range byStep {
			if len(m) < 2 {
				continue
			}
			if item := normalizeStepTitle(m[1]); item != "" {
				out = append(out, item)
			}
			if len(out) >= 8 {
				break
			}
		}
		if len(out) > 0 {
			return out
		}
	}

	parts := stepSplitPattern.Split(normalized, -1)

	out := make([]string, 0, 8)
	seen := make(map[string]struct{}, 8)
	for _, part := range parts {
		item := normalizeStepTitle(part)
		if item == "" {
			continue
		}
		key := strings.ToLower(strings.Join(strings.Fields(item), ""))
		if _, ok := seen[key]; ok {
			continue
		}
		seen[key] = struct{}{}
		out = append(out, item)
		if len(out) >= 8 {
			break
		}
	}
	return out
}

func normalizeStepTitle(raw string) string {
	item := strings.TrimSpace(raw)
	if item == "" {
		return ""
	}
	item = strings.Join(strings.Fields(item), " ")
	item = stepPrefixPattern.ReplaceAllString(item, "")
	item = stepIntroPattern.ReplaceAllString(item, "")
	item = stepLeadingFirst.ReplaceAllString(item, "")
	item = strings.Trim(item, "：:，。！？、 ")
	if item == "" {
		return ""
	}
	if len([]rune(item)) > 64 {
		item = string([]rune(item)[:64])
	}
	return strings.TrimSpace(item)
}
