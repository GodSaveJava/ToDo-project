# Coaching Phase 5 Closure Report

## Status
- Date: 2026-05-31
- Scope: backend coaching refactor closure review
- Result: Phase 5 can be treated as functionally closed, with limited follow-up risks

## Why This Report Exists

Phase 5 was the point where the coaching backend stopped being a single
patch-driven file and started becoming a layered pipeline.

The goal of this report is to record:

- what was actually completed
- which structural risks were removed
- what still needs attention later
- why we should stop large-scale splitting for now

This report is not a product spec.
It is a backend refactor closure note.

## What Phase 5 Was Trying To Achieve

Phase 5 focused on turning the backend coaching module into a pipeline with
clear ownership:

- `service.go` should orchestrate
- stage resolution should be explicit
- focus resolution should be explicit
- suggestion generation should be centralized
- reply flow and copy should be isolated
- fallback behavior should become conservative

This phase was also used to remove source-level mojibake from the most important
backend files.

## What Is Now In Place

The backend coaching module is now split into these layers:

- `backend/internal/coaching/service.go`
  - orchestration only
- `backend/internal/coaching/stage_resolver.go`
  - stage resolution
- `backend/internal/coaching/focus_resolver.go`
  - focus resolution and shared domain rules
- `backend/internal/coaching/suggestion_engine.go`
  - suggestion generation and sanitization
- `backend/internal/coaching/reply_flow.go`
  - reply assembly flow and LLM call path
- `backend/internal/coaching/reply_actions.go`
  - action derivation from stage
- `backend/internal/coaching/reply_state.go`
  - plan-lock and reply-state trigger phrases
- `backend/internal/coaching/reply_copy.go`
  - reply fallback copy and message formatting
- `backend/internal/coaching/llm_suggestion_parser.go`
  - fenced JSON parsing and structured suggestion extraction
- `backend/internal/coaching/done_summary.go`
  - done-summary output
- `backend/internal/coaching/profile_state.go`
  - profile defaults and normalization
- `backend/internal/coaching/motivational_copy.go`
  - nudge/recovery copy
- `backend/internal/coaching/keyword_helpers.go`
  - shared keyword helpers
- `backend/internal/coaching/step_parser.go`
  - lightweight step extraction

## Structural Risks That Were Removed

### 1. Stage and actions are no longer split-brain

Before the refactor, `join_plan` visibility could drift because stage and
actions were effectively inferred from overlapping but separate logic.

Current state:

- `Analyze()` resolves `result.Stage`
- `buildReplyActions(result.Stage)` derives actions from stage

This means the action set now follows the stage contract, instead of
re-deriving planning behavior from raw user text.

### 2. Final focus goal and focus domain are now aligned

Previously, the reply layer could refine the goal while `FocusDomain` still
came from an earlier intermediate result.

Current state:

- `result.FocusGoal = resolveFinalFocusGoal(...)`
- `result.FocusDomain = resolveTaskDomain(input, result.FocusGoal)`

This reduces contract drift like:

- `focusGoal = 联系老师问清楚要求`
- `focusDomain = report`

### 3. Reply fallback no longer guesses task domain from raw input

Previously, `ensureReplySuggestions(...)` could re-detect a task domain from the
full input string, even after focus had already been resolved elsewhere.

That made it possible for background words like `报告` to reintroduce a report
starter after the actual focus had already shifted to `contact`.

Current state:

- `ensureReplySuggestions(focusDomain, suggestions)` consumes the resolved
  domain first
- only the empty-domain case falls back to a generic suggestion

This makes the reply fallback follow the same focus source as the rest of the
pipeline.

### 4. Task-domain keyword rules are now centralized

Previously, domain keywords were duplicated across:

- `detectTaskDomain`
- `detectFocusedTaskDomain`
- `collectTaskDomains`

Current state:

- `allTaskDomainRules`
- `focusedTaskDomainRules`

are the shared source of truth for domain detection and domain collection.

This lowers the chance of adding a new domain in one place and forgetting the
others.

### 5. Source-level mojibake was removed from core backend files

The following files were explicitly cleaned to readable Chinese source:

- `focus_resolver.go`
- `reply_flow.go`
- `step_parser.go`
- `suggestion_engine.go`
- `service_test.go`

Other core files were verified to be valid UTF-8 source, even when PowerShell
display was noisy:

- `reply_copy.go`
- `reply_state.go`

## Behavior We Explicitly Preserved

The refactor did not intentionally change the core product behavior.

The following key behavior stayed under test:

- `V11`: no-plan-yet multi-turn flow stays `refine_only`
- `V20`: mixed-task-without-priority stays lightweight and does not escalate
- communication blocker cases do not fall back to report starters
- stage contracts remain stable:
  - `refine_only`
  - `soft_refine_with_join_available`
  - `plan_ready`
- tone changes affect copy, not action semantics

## Testing Coverage Added Or Strengthened

Mechanism-level backend coverage now explicitly protects:

- stage contract
- action derivation from stage
- focus-domain alignment with final goal
- mixed-task fallback non-escalation
- structured LLM suggestion parsing
- suggestion sanitization boundaries
- reply-state readable Chinese trigger phrases
- reply fallback readable Chinese copy
- focused-domain reply fallback behavior
- shared domain-rule behavior

Representative tests include:

- `TestAnalyzeStageContractRefineOnlySuppressesJoinPlan`
- `TestAnalyzeStageContractSoftRefineKeepsJoinPlanAvailable`
- `TestBuildReplyActionsDerivedFromStage`
- `TestFocusDomainAlwaysMatchesFinalGoal`
- `TestAnalyzeFallbackDoesNotEscalateMixedTasksWithoutPriority`
- `TestParseLLMSuggestionsTrimsJSONFenceAndSanitizes`
- `TestEnsureReplySuggestionsPrefersFocusedDomainOverBackgroundKeywords`
- `TestCollectTaskDomainsUsesSharedRuleSet`

## Why Phase 5 Can Stop Here

Phase 5 should stop here because the remaining issues are no longer “this file
is too large” problems.

At this point:

- orchestration is isolated
- stage ownership is explicit
- focus ownership is explicit
- suggestion ownership is centralized
- reply fallback no longer forms a second domain detector

Further splitting right now would mostly create smaller files without removing a
meaningful architectural risk.

That is a bad trade:

- more file movement
- more churn
- little product or reliability gain

So the correct move is to stop broad splitting and switch back to:

- behavior validation
- targeted follow-up cleanup
- product iteration

## Remaining Follow-Up Risks

These are real but non-blocking:

### 1. `service.go` still owns rule-trigger orchestration

`Analyze()` still directly performs:

- avoidance detection
- recovery detection
- nudge emission gating

This is acceptable for now because it is orchestration logic, not a second
hidden pipeline. But if more rule types are added later, this should be watched.

### 2. `suggestion_engine.go` is still a large semantic module

It is cleaner and more readable now, but it still combines:

- sanitization
- semantic-family heuristics
- primary/support/bait derivation
- fallback normalization

That is not currently urgent, but it is the next most likely place to become
dense again.

### 3. Frontend and real-device behavior still need periodic regression checks

Phase 5 stabilized backend structure, but final user experience still depends
on:

- frontend rendering of stage/actions
- real-device network and auth flows
- tone and copy perception

So structural closure is not the same as “all UX work is complete”.

## Recommended Next Steps

### Immediate next step

Move out of broad backend refactor mode and back into controlled validation:

1. run high-value real-device regression again
2. confirm:
   - `V11`
   - `V20`
   - communication blocker cases
   - tone-specific reply variants

### Short-term follow-up

If behavior remains stable:

1. keep backend structure as-is
2. shift effort to frontend interaction polish and product experience
3. only reopen backend refactor if:
   - a new class of drift appears
   - `suggestion_engine` becomes the new main maintenance bottleneck

### Documentation follow-up

Update planning context so future work assumes:

- Phase 5 is closed
- stage/focus/reply ownership is now stable enough
- future backend changes should prefer local targeted adjustments over another
  wide split

## Closure Summary

Phase 5 succeeded.

It did not just move code into more files.
It removed the main structural problems that were causing repeated drift:

- stage/action divergence
- focus/domain divergence
- fallback re-detection
- duplicated domain keyword ownership

Backend coaching is now in a state where future bugs are more likely to be
feature-level or product-level issues, not hidden ownership problems.
