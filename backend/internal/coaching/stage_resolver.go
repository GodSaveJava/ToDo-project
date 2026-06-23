package coaching

func resolveAnalyzeStage(input string, planLocked bool) AnalyzeStage {
	if planLocked || prefersRefineBeforePlanInput(input) {
		return StageRefineOnly
	}
	if hasExplicitOrganizeInvite(input) {
		return StageSoftRefineWithJoinAvailable
	}
	return StagePlanReady
}
