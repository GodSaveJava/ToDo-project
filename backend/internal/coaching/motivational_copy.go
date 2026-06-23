package coaching

func buildNudge(level Intensity) string {
	switch level {
	case IntensityGentle:
		return "我知道你现在有点想躲开，我们先做一个 2 分钟的最小动作：先把第一步的标题写出来。做完再决定下一步。"
	case IntensityFocused:
		return "先别拉长战线：现在只做主线第一步 3 分钟。完成后你可以选择继续，或者切到一个恢复动作。"
	default:
		return "我理解你现在想回避。先给自己一个最小动作：只做第一步 3 分钟；如果还是难，我们再切到替代动作。"
	}
}

func buildRecovery(level Intensity) string {
	switch level {
	case IntensityGentle:
		return "先别硬扛，我们做个恢复脚本：喝一口水，深呼吸三次，然后只做一个最小步骤。"
	case IntensityFocused:
		return "执行恢复脚本：10 秒呼吸 + 站起来活动，然后回到主线第一步，限时 3 分钟。"
	default:
		return "先恢复一下：离开屏幕 60 秒，做三次慢呼吸，再回来只推进主线第一步。"
	}
}
