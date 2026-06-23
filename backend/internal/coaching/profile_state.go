package coaching

import "fmt"

func profileKey(userID uint64) string {
	return fmt.Sprintf("coaching:profile:%d", userID)
}

func nudgeCounterKey(userID uint64) string {
	return fmt.Sprintf("coaching:nudge_counter:%d", userID)
}

func defaultProfile() Profile {
	return Profile{
		Tone:              "warm",
		CoachingIntensity: IntensityBalanced,
		NudgeFrequency:    2,
	}
}

func sanitizeProfile(p Profile) Profile {
	if p.Tone == "" {
		p.Tone = "warm"
	}
	switch p.CoachingIntensity {
	case IntensityGentle, IntensityBalanced, IntensityFocused:
	default:
		p.CoachingIntensity = IntensityBalanced
	}
	if p.NudgeFrequency < 1 || p.NudgeFrequency > 5 {
		p.NudgeFrequency = 2
	}
	return p
}
