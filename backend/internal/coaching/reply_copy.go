// Package-level note: all functions in this file are FALLBACK-ONLY.
// They are called only when the LLM-based conversational reply
// (buildLLMConversationalReply in reply_flow.go) is unavailable or returns
// an empty string. Long-term plan: delete this file once the LLM path is
// proven stable in production.
package coaching

import (
	"fmt"
	"hash/fnv"
	"strings"
)

func pickReplyVariant(seed string, variants ...string) string {
	if len(variants) == 0 {
		return ""
	}
	if len(variants) == 1 {
		return variants[0]
	}
	h := fnv.New32a()
	_, _ = h.Write([]byte(seed))
	return variants[int(h.Sum32())%len(variants)]
}

func ensureReplySuggestions(focusDomain string, suggestions []TaskSuggestion) []TaskSuggestion {
	if len(suggestions) > 0 {
		return suggestions
	}

	title := "先说说现在最想推进的那一件事"
	switch focusDomain {
	case "report":
		title = "打开文档，先写标题"
	case "ppt":
		title = "打开PPT，先写首页标题"
	case "email":
		title = "打开草稿，先写主题"
	case "contact":
		title = "打开对话框，先写第一句"
	case "organize":
		title = "先整理出一个最小区块"
	case "resume":
		title = "打开简历，先改标题"
	}

	return []TaskSuggestion{{Title: title, Kind: "mainline"}}
}

func inferCurrentGoal(input string, suggestions []TaskSuggestion) string {
	for _, item := range suggestions {
		if item.Kind == "recovery" {
			continue
		}
		title := strings.TrimSpace(item.Title)
		if title != "" {
			return title
		}
	}
	if normalized := refineMainlineTitle(normalizeSuggestionTitle(input), input); normalized != "" {
		return normalized
	}
	return "把这件事先开起来"
}

func buildReceiveSentence(input string, rule *RuleDecision, tone string) string {
	if rule != nil {
		switch rule.Type {
		case RuleRecoverySuggestion:
			switch tone {
			case "calm":
				return "先停一下，深呼吸，让神经缓一缓。"
			case "humorous":
				return "电量告急！先充个电，满血了再来。"
			default:
				return "我听出来你已经有点顶不住了，我们先别硬扛，休息一下吧。"
			}
		case RuleSoftNudge:
			switch tone {
			case "calm":
				return "避开也无妨。先只做一个最微小的动作。"
			case "humorous":
				return "想溜号？被我抓到了！来，我们速战速决，花2分钟搞定它。"
			default:
				return "我知道你现在有点想回避，别怕，我们先把动作变轻一点。"
			}
		}
	}

	lower := strings.ToLower(strings.TrimSpace(input))
	switch {
	case containsAny(lower, []string{"累", "困", "倦", "乏"}):
		switch tone {
		case "calm":
			return "信息过载了。先放下重担，做个降噪整理。"
		case "humorous":
			return "警报，CPU负荷有点高，我们先把多余的包袱抛掉。"
		default:
			return "你现在不是没想法，更像是这件事一下子太重了。"
		}
	case containsAny(lower, []string{"不知道", "不会", "怎么开始"}):
		switch tone {
		case "calm":
			return "第一步尚未清楚。我们先拆细。"
		case "humorous":
			return "万事开头难，我们先给第一步套个好上手的 buff。"
		default:
			return "我听下来，你不是不想做，而是第一步还不够清楚。"
		}
	default:
		seed := tone + "|" + input + "|none"
		switch tone {
		case "calm":
			return pickReplyVariant(seed,
				"收到。我先放慢一点，把它轻轻梳理一下。",
				"收到。我来做个整理，找个轻巧的起点。")
		case "humorous":
			return pickReplyVariant(seed,
				"雷达已扫描！我先把这团乱麻抱走一秒，帮你想想怎么破局。",
				"雷达已扫描！我先把这团很乱的线团拎开，再看看哪儿能开工。")
		default:
			return pickReplyVariant(seed,
				"我先帮你把这段话收一收，看看怎么更容易开始。",
				"我先陪你把这件事拆轻一点，看看能不能从一个小起点开始。",
				"我先把这件事放慢一点，陪你找一个更容易动的起点。",
				"我先把这件事往轻一点的方向挪，陪你找一个更好起步的点。")
		}
	}
}

func buildReplyQuestion(hasSuggestions bool, tone string) string {
	if !hasSuggestions {
		switch tone {
		case "calm":
			return pickReplyVariant("calm|nosugg|question",
				"是继续整理当前状态，还是先锁定唯一的重点？",
				"要不要先把当前状态捋清，再决定哪一块先动？")
		case "humorous":
			return pickReplyVariant("humorous|nosugg|question",
				"是继续戳当前的卡点，还是直接锁定你的主攻怪？",
				"是继续扫一遍卡点，还是直接把主攻怪点名？")
		default:
			return pickReplyVariant("warm|nosugg|question",
				"你想先告诉我最想推进的那件事，还是让我继续陪你理一理？",
				"要不要先说你最想推进的那件事，或者让我再陪你顺一顺？",
				"要不要先把你最想推进的那件事说出来，我再陪你慢慢顺一顺？")
		}
	}
	switch tone {
	case "calm":
		return pickReplyVariant("calm|sugg|question",
			"要收进计划，还是继续把第一步做极简化？",
			"要不要先放进计划，还是再把第一步缩得更轻一点？")
	case "humorous":
		return pickReplyVariant("humorous|sugg|question",
			"要把这几个小怪收进计划吗？嫌重的话我们继续砍一刀。",
			"要把这几个小怪收进计划，还是再砍一刀让它们更轻？")
	default:
		return pickReplyVariant("warm|sugg|question",
			"要不要我把这几步整理进计划里？如果还是重，我也可以再陪你缩小一点。",
			"要不要把这几步收进计划，或者我再陪你把它缩小一点？",
			"要不要先把这几步轻轻收进计划，再看要不要继续缩小？",
			"要不要先把这几步收成一个小段落，再看要不要继续往下走？")
	}
}

func buildReplyQuestionForInput(input string, hasSuggestions bool, planLocked bool, tone string) string {
	if planLocked {
		if !hasSuggestions {
			switch tone {
			case "calm":
				return pickReplyVariant("calm|planlocked|nosugg|input",
					"先只做状态记录。当前最想陈述的是哪一部分？",
					"先把状态记下来，你现在最想说的是哪一块？")
			case "humorous":
				return pickReplyVariant("humorous|planlocked|nosugg|input",
					"聊天区已经锁定为树洞模式。来，今天最想吐槽哪一关？",
					"聊天区已经切成树洞模式。来，今天最想吐槽哪一个 boss？")
			default:
				return pickReplyVariant("warm|planlocked|nosugg|input",
					"你可以先继续说，我先陪你把这团感觉理一理。你现在最想先说的是哪一块？",
					"你可以先继续说，我先陪你把这团感觉顺一顺。你现在最想先说的是哪一块？")
			}
		}
		switch tone {
		case "calm":
			return pickReplyVariant("calm|planlocked|sugg|input",
				"暂不进入计划，只做细化。当前最卡的部分是？",
				"先不进计划，继续细化一下。你现在最卡的那一块是？")
		case "humorous":
			return pickReplyVariant("humorous|planlocked|sugg|input",
				"不急着建宏大计划，先拆细节。哪个怪最卡？",
				"宏大计划先放一边，先拆怪。哪个怪现在最卡？")
		default:
			return pickReplyVariant("warm|planlocked|sugg|input",
				"那我们先不急着定下来，先陪你把它理顺一点。你现在最卡的是哪一块？",
				"那我们先别急着定，先陪你把它理顺一点。你现在最卡的是哪一块？",
				"那我们先不急着定，先把它轻轻理顺。你现在最卡的是哪一块？")
		}
	}
	if prefersRefineBeforePlanInput(input) {
		if hasMixedTaskDomainsWithoutPriority(input) {
			switch tone {
			case "calm":
				return pickReplyVariant("calm|mixed|refine|input",
					"多重任务并存。先筛出唯一的首要行动，再做极简化。",
					"多个任务都在场。先挑出唯一该先动的那个，再继续缩小。")
			case "humorous":
				return pickReplyVariant("humorous|mixed|refine|input",
					"任务太多脑袋打结！先点名最显眼的怪，还是再缩一缩范围？",
					"任务太多脑袋打结！先挑一个最显眼的怪消灭，还是继续缩范围？")
			default:
				return pickReplyVariant("warm|mixed|refine|input",
					"要不我先帮你挑出现在最该先动的那一件，再把它缩小一点？",
					"要不我先帮你挑出最该先动的那一件，再继续缩小？")
			}
		}
		switch tone {
		case "calm":
			return pickReplyVariant("calm|refine|input",
				"先针对最复杂的板块降噪，确认低刺激起步动作？",
				"先把最复杂的那一块降噪，确认一个低刺激的起步动作？")
		case "humorous":
			return pickReplyVariant("humorous|refine|input",
				"先给最让人头大的那一块理一理，找一个最软的切入口？",
				"先给最让人头大的那一块理一理，找到最软的切入口？")
		default:
			return pickReplyVariant("warm|refine|input",
				"要不我先帮你把现在最乱的那一块理顺一点，再找最容易动的第一步？",
				"要不我先帮你把现在最乱的那一块理顺一点，先找到最容易动的第一步？",
				"要不我先帮你把现在最乱的那一块先放轻一点，再找最容易动的第一步？")
		}
	}
	if hasExplicitOrganizeInvite(input) {
		if !hasSuggestions {
			switch tone {
			case "calm":
				return pickReplyVariant("calm|organize|nosugg|input",
					"要不要我先带你拆两步，看看哪一步最容易先动？",
					"要不要先拆成两三步，我陪你找最容易先动的那一步？")
			case "humorous":
				return pickReplyVariant("humorous|organize|nosugg|input",
					"来，整理怪先上桌。要我先帮你拆前几步，还是直接抓最容易动的那一块？",
					"来，整理怪先上桌。要我先帮你拆几步，还是先点名最容易动的 boss？")
			default:
				return pickReplyVariant("warm|organize|nosugg|input",
					"要不我先帮你把它理成两三步，看看哪一步最容易先动？",
					"要不我先帮你把它理成几步，先找最容易动的那一块？",
					"要不我先帮你把它理成三小步，先找最容易动的那一步？",
					"要不我先帮你把它理成四个轻一点的小步，先找最容易动的那一步？")
			}
		}
		switch tone {
		case "calm":
			return pickReplyVariant("calm|organize|sugg|input",
				"当前已有步骤。要继续做极简化，还是维持现有路线？",
				"当前已有步骤。要把它再缩轻一点，还是先沿着现在这条线走？")
		case "humorous":
			return pickReplyVariant("humorous|organize|sugg|input",
				"关卡步骤已生成。是直接开打，还是继续削弱难度？",
				"关卡步骤已生成。要直接开打，还是继续砍一刀难度？")
		default:
			return pickReplyVariant("warm|organize|sugg|input",
				"要不我先帮你把它收成两三步，或者再帮你把第一步缩小一点？",
				"要不我先帮你把它整理成几步，再看看第一步能不能更轻？")
		}
	}
	return buildReplyQuestion(hasSuggestions, tone)
}

func formatReplyMessage(reply *AnalyzeReply, tone string) string {
	if reply == nil {
		return ""
	}

	parts := make([]string, 0, 4)
	if strings.TrimSpace(reply.Receive) != "" {
		parts = append(parts, strings.TrimSpace(reply.Receive))
	}
	if strings.TrimSpace(reply.Goal) != "" {
		switch tone {
		case "calm":
			goalMsg := pickReplyVariant("calm|goal|"+reply.Goal,
				fmt.Sprintf("当前聚焦：%s。", reply.Goal),
				fmt.Sprintf("先盯住这一块：%s。", reply.Goal))
			parts = append(parts, goalMsg)
		case "humorous":
			goalMsg := pickReplyVariant("humorous|goal|"+reply.Goal,
				fmt.Sprintf("今日主攻怪已被锁定：%s！", reply.Goal),
				fmt.Sprintf("这一关的主攻怪已经点名：%s！", reply.Goal))
			parts = append(parts, goalMsg)
		default:
			goalMsg := pickReplyVariant("warm|goal|"+reply.Goal,
				fmt.Sprintf("我听下来，你现在最想推进的是：%s。", reply.Goal),
				fmt.Sprintf("我先帮你盯住这件事：%s。", reply.Goal),
				fmt.Sprintf("我先把注意力放在这件事上：%s。", reply.Goal),
				fmt.Sprintf("我先陪你盯紧这件事：%s。", reply.Goal))
			parts = append(parts, goalMsg)
		}
	}
	if len(reply.Suggestions) > 0 {
		switch tone {
		case "calm":
			listHeader := pickReplyVariant("calm|header|"+reply.Goal,
				"低刺激起步动作：",
				"先从这几个轻动作开始：",
				"先从最小的一步开始：")
			lines := []string{listHeader}
			for index, item := range reply.Suggestions {
				title := strings.TrimSpace(item.Title)
				if title == "" {
					continue
				}
				lines = append(lines, fmt.Sprintf("%d. %s", index+1, title))
				if len(lines) >= 4 {
					break
				}
			}
			parts = append(parts, strings.Join(lines, "\n"))
		case "humorous":
			listHeader := pickReplyVariant("humorous|header|"+reply.Goal,
				"破局推荐连招：",
				"开打顺序建议：")
			lines := []string{listHeader}
			for index, item := range reply.Suggestions {
				title := strings.TrimSpace(item.Title)
				if title == "" {
					continue
				}
				lines = append(lines, fmt.Sprintf("%d. %s", index+1, title))
				if len(lines) >= 4 {
					break
				}
			}
			parts = append(parts, strings.Join(lines, "\n"))
		default:
			listHeader := pickReplyVariant("warm|header|"+reply.Goal,
				"我们可以先从这几步开始：",
				"先从这几个小步骤开个头：",
				"先从最轻的一步开始：")
			lines := []string{listHeader}
			for index, item := range reply.Suggestions {
				title := strings.TrimSpace(item.Title)
				if title == "" {
					continue
				}
				lines = append(lines, fmt.Sprintf("%d. %s", index+1, title))
				if len(lines) >= 4 {
					break
				}
			}
			parts = append(parts, strings.Join(lines, "\n"))
		}
	}
	if strings.TrimSpace(reply.Question) != "" {
		parts = append(parts, strings.TrimSpace(reply.Question))
	}
	return strings.Join(parts, "\n\n")
}
