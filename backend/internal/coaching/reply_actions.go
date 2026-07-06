package coaching

// buildReplyActions derives the action set directly from the resolved stage.
// This is the single source of truth for which actions are available,
// eliminating the previous dual-track decision chain (stage vs actions).
func buildReplyActions(stage AnalyzeStage) []ReplyAction {
	switch stage {
	case StageRefineOnly:
		return []ReplyAction{
			ActionKeepTalking,
			ActionMakeLighter,
			ActionWrongGoal,
		}
	case StageSoftRefineWithJoinAvailable:
		// join_plan is available but placed last to signal "possible, not primary"
		return []ReplyAction{
			ActionKeepTalking,
			ActionMakeLighter,
			ActionWrongGoal,
			ActionJoinPlan,
		}
	default: // StagePlanReady
		return []ReplyAction{
			ActionJoinPlan,
			ActionMakeLighter,
			ActionWrongGoal,
			ActionKeepTalking,
		}
	}
}
