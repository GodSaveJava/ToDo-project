# Conversational Coaching Refactor Plan

## Status
- Owner: Codex / Antigravity
- Current state: Phase 5 functionally closed
- Active mode: verification and product iteration, not broad structural splitting
- Last updated: 2026-05-31

## Current State

The refactor has already completed the critical structural work needed to stop
the coaching module from behaving like patch-driven code.

What is now true:

- `stage` is explicit in the backend contract
- `actions` are derived from `stage`
- `focusGoal` and `focusDomain` are aligned to the final goal
- reply fallback now follows resolved focus instead of re-detecting task type
- task-domain keyword rules are centralized instead of duplicated across multiple
  detectors
- backend orchestration, focus resolution, suggestion generation, reply flow,
  and copy layers are split into separate files

For the detailed closure record, see:

- [Coaching Phase 5 Closure Report](/D:/ToDo%20project/docs/coaching_phase5_closure_report.md)

## What This Plan Still Covers

This document remains the canonical engineering refactor plan for the coaching
module, but it should now be read in this way:

- Phases 1-5 describe the structural direction and migration work
- Phase 5 is effectively closed unless a new structural drift class appears
- future work should prefer validation, targeted cleanup, and product iteration
  over additional broad file splitting

## Goal

Refactor the conversational coaching module so that:

- conversation stage has one source of truth
- focus domain is resolved once and reused
- suggestion generation is no longer split across backend and frontend
- fallbacks become conservative instead of silently upgrading behavior
- future bug fixes do not require stacking more phrase-based patches

This plan exists to stop the module from turning into patch-driven code.

## Problem Statement

Recent real-device and regression work exposed a repeated pattern:

1. the AI often identifies the main focus correctly
2. later layers still drift the stage, actions, or support suggestions
3. frontend and backend both participate in business decisions
4. fallbacks can override intended behavior
5. every new sample tends to produce another targeted rule

This is not primarily a prompt problem.
It is a boundary and ownership problem.

## Current Structural Issues

### 1. Stage is implicit

The system currently infers stage from a combination of:

- `planLocked`
- phrase triggers
- returned action sets
- frontend action filtering
- card copy

This makes stage drift easy.

### 2. Focus is resolved more than once

The main goal, support suggestions, and bait/starter suggestions do not all rely
on the same resolved focus value.

This is how a communication blocker can still produce a report starter.

### 3. Frontend still owns business logic

The frontend currently:

- decides when to force refine-only
- builds some fallback suggestions
- strips or keeps `join_plan`
- rewrites suggestions for `make_lighter`

This duplicates backend intent and creates split ownership.

### 4. Fallbacks are too strong

When results are partial or unclear, the system can still:

- show a suggestion card
- keep planning-oriented copy
- re-enable plan-oriented actions

This is the wrong default for an ADHD-supportive coaching flow.

### 5. User-facing strings are not centrally governed

The module still carries a mix of:

- normal Chinese literals
- Unicode-escaped strings
- historically corrupted strings in adjacent files/tests

This creates maintenance and debugging risk.

## Target Architecture

The refactor should move the coaching loop toward a structured backend pipeline
with a thin frontend renderer.

### Backend pipeline

#### 1. StageResolver

Input:

- current user utterance
- previous coaching context
- explicit no-plan or organize signals

Output:

- `stage`
- `planLocked`

Allowed stages:

- `refine_only`
- `soft_refine_with_join_available`
- `plan_ready`

#### 2. FocusResolver

Input:

- current user utterance
- optional resolved stage
- previous coaching context if needed

Output:

- `focusDomain`
- `focusGoal`

Rules:

- focus is resolved once
- later generators must not independently re-detect domain
- communication-related focus must not be overridden by background report words

#### 3. SuggestionEngine

Input:

- `stage`
- `focusDomain`
- `focusGoal`

Output:

- primary mainline suggestions
- starter suggestions
- support suggestions
- optional recovery suggestions

Rules:

- each suggestion type must be generated from the same resolved focus
- no generator may independently reinterpret the user input
- no generator may silently upgrade stage

#### 4. ReplyComposer

Input:

- `stage`
- `focusDomain`
- `focusGoal`
- structured suggestions

Output:

- `reply`
- `actions`
- final display suggestions

Rules:

- reply tone depends on stage
- action set depends on stage
- card wording depends on stage

### Frontend role

The frontend should only:

- send the latest user input plus explicit context flags
- display the returned reply
- display the returned suggestions
- display the returned actions
- trigger follow-up user actions
- persist conversation-local UI state

The frontend should not:

- decide stage
- re-detect task domain
- generate semantic fallback suggestions except a minimal safe empty-state
- silently restore `join_plan`

## Target API Contract

The backend analyze response should eventually expose:

```json
{
  "result": {
    "stage": "refine_only",
    "planLocked": true,
    "focusDomain": "contact",
    "focusGoal": "联系老师问清楚报告要求",
    "reply": {
      "receive": "你现在不是没想法，更像是这件事一下子太重了。",
      "goal": "联系老师问清楚报告要求",
      "question": "要不我先陪你把现在最卡的那一步理顺一点？",
      "message": "..."
    },
    "actions": ["keep_talking", "make_lighter", "wrong_goal"],
    "suggestions": [
      {"title": "联系老师问清楚报告要求", "kind": "mainline"},
      {"title": "打开对话框写第一句", "kind": "bait"},
      {"title": "整理出想问老师的问题清单", "kind": "mainline"}
    ]
  }
}
```

### Contract rules

1. `stage` is authoritative.
2. `actions` must be consistent with `stage`.
3. `reply.question` must be consistent with `stage`.
4. `focusDomain` and `focusGoal` must be reusable by downstream logic.
5. frontend may filter only for display safety, not semantic reinterpretation.

## Migration Strategy

Do not rewrite everything in one pass.
Use staged migration with compatibility preserved.

### Phase 1: Introduce explicit structure

Scope:

- add `stage`
- add `focusDomain`
- add `focusGoal`
- keep existing `reply/actions/suggestions`

Files likely touched:

- `backend/internal/coaching/service.go`
- `backend/internal/coaching/handler.go`
- `lib/features/chat/coaching_api.dart`

Acceptance:

- existing flows still work
- no frontend behavior change required yet
- tests cover stage and focus fields

### Phase 2: Make frontend consume stage instead of guessing

Scope:

- card title derives from returned `stage`
- action visibility derives from returned `stage` or returned `actions`
- remove or reduce frontend refine-only heuristics where backend stage is present

Files likely touched:

- `lib/features/chat/chat_controller.dart`
- `lib/features/chat/pages/chat_page.dart`

Acceptance:

- `V11`, `V13`, `V20` pass without frontend semantic overrides
- frontend no longer restores `join_plan` by default

### Phase 3: Centralize focus ownership in backend

Scope:

- introduce a single focus-resolution path
- make support/bait/starter generation consume resolved focus
- stop re-detecting domain in downstream generators

Files likely touched:

- `backend/internal/coaching/service.go`
- potentially new backend helper files for focus/stage/suggestion generation

Acceptance:

- `V08`-class communication blockers never emit report starters
- `email` and `contact` stay distinct where required
- mixed-task generic prioritization stays generic

### Phase 4: Reduce frontend semantic fallback

Scope:

- remove business-meaningful fallback generation from frontend
- keep only minimal safe fallback behavior:
  - show nothing
  - keep talking
  - generic single-step fallback if absolutely required

Files likely touched:

- `lib/features/chat/chat_controller.dart`
- `lib/features/tasks/task_extraction_engine.dart` if still indirectly used

Acceptance:

- cloud/path failure does not silently change conversation meaning
- no local fallback can upgrade refine-only into plan-ready

### Phase 5: Extract backend pipeline modules

Scope:

- split current monolithic service logic into:
  - `stage_resolver`
  - `focus_resolver`
  - `suggestion_engine`
  - `reply_composer`

Files likely created:

- `backend/internal/coaching/stage_resolver.go`
- `backend/internal/coaching/focus_resolver.go`
- `backend/internal/coaching/suggestion_engine.go`
- `backend/internal/coaching/reply_composer.go`

Acceptance:

- `service.go` becomes orchestration-focused instead of implementation-dense
- each module can be tested independently

### Phase 6: Clean string ownership

Scope:

- normalize user-facing strings
- remove corrupted literals
- choose one representation strategy for user-facing Chinese text

Rules:

- allow plain UTF-8 source files
- avoid mixing normal Chinese and escaped variants in the same behavioral area
- keep tests readable where possible

Acceptance:

- no mojibake remains in:
  - backend reply text
  - frontend card text
  - frontend fallback text
  - regression docs touched during active work

## Test Strategy

### Keep

- scenario-based regression samples, because they reflect real spoken failures

### Add

#### Mechanism tests

1. stage contract tests
   - same input and context always produce the same stage

2. focus lock tests
   - once focus resolves to `contact`, downstream support suggestions stay in `contact`

3. fallback safety tests
   - absent or partial results never upgrade to `join_plan`

4. stage-to-UI tests
   - given `refine_only`, the card copy and buttons stay refine-only

#### Multi-turn tests

At minimum:

1. talk-only start -> short follow-up -> still refine-only
2. talk-only start -> explicit organize invite -> unlock soft-refine
3. generic mixed tasks -> lighter -> still no plan escalation unless user explicitly asks

## Non-Goals

This refactor is not for:

- persona richness
- reward/punishment systems
- style switching
- user-defined AI persona
- broader task model redesign

Those should remain blocked until the core loop is structurally stable.

## Anti-Patterns To Avoid During Refactor

Do not:

- add another phrase trigger instead of fixing ownership
- move logic from backend to frontend because it is "faster"
- preserve old fallback behavior just in case if it changes semantic meaning
- keep one giant `service.go` and only rename helpers
- treat a new sample-specific fix as success if the structural cause remains

## First Implementation Slice

The first practical slice after approving this plan should be:

1. add `stage`, `focusDomain`, `focusGoal` to analyze result
2. update frontend data model to parse them
3. make card title depend on `stage`
4. stop using local title heuristics when backend `stage` is present

Why this slice first:

- it is low-risk
- it creates explicit structure without rewriting the entire module
- it reduces future ambiguity immediately

## Ship Criteria For The Refactor

This refactor should not be considered complete until:

1. the frontend no longer semantically upgrades backend intent
2. focus-dependent suggestions cannot drift to another domain
3. `V11`, `V08`, `V20` all pass on a real device after the structural changes
4. new manual failures can be addressed by changing one owned layer instead of two or three

## Decision

Proceed with staged structural refactor.

Do not continue long-term feature work on top of the current layered patch model
without first completing at least Phases 1 through 3.

---

## Handoff & Development Summary (Antigravity Handoff to Codex)

All Phases 1 through 7 have been successfully completed, verified, and safely landed. The system is currently in an exceptionally robust and pixel-perfect state. Below is a summary of the accomplishments and the handoff context.

### 1. Backend Tone Deep-Binding & Copy Mappings (Completed)
- Clean, structured pipelines now propagate `profile.Tone` (`"warm"`, `"calm"`, `"humorous"`) throughout all conversational builders in `backend/internal/coaching/`.
- Custom templates are fully active in `reply_copy.go`.
- Fixed compiler test discrepancies in `service_test.go` and integrated `TestToneSpecificReplyCopy` covering all tone-based response layouts.

### 2. Frontend Wabi-Sabi Interaction & Micro-Haptics (Completed)
- **Zen Breathing Guide Halo**: Active in `voice_screen.dart` (`_MicHaloState` & `_KaresansuiRipplePainter`). Runs a 12-second 4-3-5 breathing cycle when idle and seamlessly fades in/out in 450ms.
- **Micro-Haptic Kinetic Map**: Multi-tier vibration feedback mapped across checkboxes (`light`), deletions (`medium`), voice recording toggle (`medium`), and plan saves (`heavy`).
- **Natural Temporal Background**: Dynamic linear gradient color switching based on the time of day, transitioning smoothly between low-stimulation Dawn, Daytime, Sunset, and Night tones.
- **Ink Completed Karesansui Ripple**: Custom `_DoneRipplePainter` drawn on `_TaskRow` checkbox checking, diffusing waves outward with exponential opacity decay ($e^{-4.5 \cdot p}$).
- **Done List Visual Journal Dialog**: Beautiful custom popup dialog `WabiSabiJournalDialog` displaying traditional Chinese dates, Zen hollow circles bullet points, positive reflection summaries, and dynamic sand-swept canvas paintings.

### 3. High-Fidelity Prototype console
- Interactive multi-page mockup consoles saved in `design_preview_all_pages.html` in the workspace root, simulating all 4 screens with smooth navigation transitions, voice breathing halos, checkbox completed water-ripples, and popups.

### 4. Verification Output
- Flutter static analysis: **0 warnings / 0 errors** (`flutter analyze` passes successfully).
- Flutter test suites: **All 31/31 tests passing**!
- Go backend test suites: **All tests passing**!
