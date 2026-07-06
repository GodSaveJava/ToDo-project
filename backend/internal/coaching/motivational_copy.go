package coaching

func buildNudge(intensity Intensity) string {
	switch intensity {
	case IntensityGentle:
		return "It makes sense to avoid it. Try only one tiny two-minute action: write the first-step title."
	case IntensityFocused:
		return "Keep the scope short: do the first main step for three minutes, then decide what comes next."
	default:
		return "Make the action lighter: do only the first step for three minutes. If it is still hard, shrink it again."
	}
}

func buildRecovery(intensity Intensity) string {
	switch intensity {
	case IntensityGentle:
		return "Pause first. Drink water, take three slow breaths, then return to one tiny step."
	case IntensityFocused:
		return "Run a 60-second reset: step away from the screen, move a little, then return to the first step for three minutes."
	default:
		return "Reset for a minute, breathe slowly three times, then come back to just one mainline step."
	}
}
