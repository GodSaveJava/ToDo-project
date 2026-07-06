# Coaching Development Guardrails

## Status
- Active
- Owner: Codex
- Last updated: 2026-05-19

## Purpose

This file records hard-won guardrails for the conversational coaching module.
It exists to prevent repeat failures caused by patch-style iteration,
state drift, and over-aggressive fallbacks.

Future work on the following areas should check this file first:

- `backend/internal/coaching/service.go`
- `backend/internal/coaching/handler.go`
- `lib/features/chat/chat_controller.dart`
- `lib/features/chat/coaching_api.dart`
- `lib/features/chat/pages/chat_page.dart`
- `lib/features/voice/voice_screen.dart`

## Bug Summary: 2026-05-19 Real-Device V11 Failure

### Symptom

Manual real-device testing of sample `V11` exposed three user-visible failures:

1. The conversation initially behaved like `refine-only`, but later showed
   `join_plan`.
2. Suggestion titles became garbled in the UI.
3. The card copy felt like a plan-confirmation card even in a
   "not yet, just let me talk" state.

### Root Cause

This was not a single-rule mistake. It was a three-layer failure:

1. **Turn-local decision making**
   - The backend analyzed only the latest user utterance.
   - "not yet / just let me talk" was treated as a phrase trigger,
     not as conversation state.
   - A later short follow-up could silently re-enable `join_plan`.

2. **Over-strong frontend fallback**
   - When `actions` came back empty, the frontend filled in a full default
     action set including `join_plan`.
   - Local reply branches also reused default actions too aggressively.

3. **Corrupted string constants**
   - Some reply and suggestion strings still existed in mojibake/corrupted form.
   - This created real garbled output, not just terminal display noise.

### Category

Treat this as a **state-boundary bug**, not a prompt-quality bug.

The true failure was:

> We allowed conversation stage, action availability, and fallback behavior
> to be inferred separately in multiple layers instead of coming from one
> controlled source.

## Non-Negotiable Rules

### 1. Stage must have one source of truth

Conversation stage must be explicit and authoritative.

Do not rely on:

- button combinations as implicit stage
- UI copy as implicit stage
- phrase triggers alone as implicit stage

When possible, represent stage directly, such as:

- `refine_only`
- `soft_refine_with_join_available`
- `plan_ready`

The backend should decide stage. The frontend should render it.

### 2. "Not yet" is state, not just wording

If the user expresses:

- "not yet"
- "don't add it to plan yet"
- "just let me talk first"
- "don't rush to a solution"

that must be treated as conversation state that survives across turns until
explicitly released.

Do not let a later short utterance silently clear that state.

### 3. Fallbacks must be conservative

When uncertain, the system must under-commit instead of over-committing.

Allowed conservative fallback behavior:

- keep talking
- ask a softer refinement question
- give one generic first-step suggestion

Disallowed aggressive fallback behavior:

- auto-restoring `join_plan`
- showing a planning card by default
- inventing a full suggestion set when confidence is low

Rule of thumb:

> Better to delay planning than to falsely push planning.

### 4. The frontend must not invent planning authority

Frontend code may format and render actions, but it must not silently
upgrade a conversational state into a planning state.

Specifically:

- empty actions must not mean "show all default actions"
- local helper branches must not re-enable `join_plan` unless explicitly intended
- UI should not use fixed plan-oriented copy for all states

### 5. Strings must be normalized before shipping

Any user-facing text added to this module must be checked for encoding safety.

Never ship a change if the same area contains a mix of:

- clean Chinese literals
- Unicode escapes
- mojibake/corrupted text

Before merging coaching changes, inspect user-facing strings in:

- backend replies
- frontend fallback replies
- button labels
- card titles
- snackbars

### 6. Multi-turn bugs require multi-turn tests

Single-turn `analyze(input)` coverage is not enough.

Every time we add or change stage logic, we must ask:

> What happens on the next user turn?

At least one regression should cover:

1. first turn sets the stage
2. second turn is short / noisy / ambiguous
3. stage must remain correct

### 7. Manual failures become source-of-truth fixtures

When a real-device failure appears:

1. record the exact user utterance
2. record expected focus and expected stage
3. add it to the regression sample list
4. add an automated regression where feasible
5. only then change logic

Do not fix first and document later.

## Required Pre-Change Checklist

Before editing the coaching loop, check:

1. Does this change affect stage, actions, or reply question tone?
2. Could this change re-enable `join_plan` earlier than intended?
3. Could this change cause frontend fallback to override backend intent?
4. Does this change add or touch user-facing Chinese strings?
5. Is there a multi-turn regression for the state this change affects?

If any answer is "yes", update tests and manual samples as part of the same task.

## Required Pre-Ship Checklist

Before considering a coaching-flow change done:

1. Run backend regression tests for coaching.
2. Run frontend tests covering chat suggestion flow.
3. Re-check `V11`-class behavior:
   - talk-only
   - no `join_plan`
   - no plan-first wording
4. Re-check a second-turn follow-up after a talk-only start.
5. Inspect visible strings for mojibake in both:
   - chat page
   - voice page

## Anti-Patterns

Do not repeat these patterns:

- "If actions are empty, just show the default action set"
- "If the sentence no longer says not-yet, assume planning is fine now"
- "Use one confirmation-card title for all stages"
- "Fix a real-device bug by adding one more phrase trigger only"
- "Assume garbled strings are only terminal display issues"

## Working Principle Going Forward

For this module, optimize for:

- explicit state
- conservative fallback
- multi-turn correctness
- string safety
- real-device regression discipline

Not for:

- quick phrase-based patching
- UI-side stage guessing
- optimistic default actions

## Standing Reminder

If a bug looks like "the first reply was right, then the UI drifted later",
assume **state ownership is broken** before assuming prompt quality is broken.

## Verification Outcome: 2026-05-19 Real-Device Re-test

After the `planLocked` state fix and corrupted-string cleanup, the V11 path
was re-tested on a real device.

### Verified behavior

1. First turn with a clear "not yet / just let me talk" signal did **not**
   show `join_plan`.
2. A short second-turn follow-up still did **not** show `join_plan`.
3. The second turn and later turns no longer produced garbled Chinese text.
4. When the user later shifted from "just talk" to explicit willingness to
   organize or commit, `join_plan` became available again.

### What this confirms

- Cross-turn plan locking is working.
- Conservative frontend action handling is working.
- The repaired backend prompt / reply string path is working.
- The desired pacing rule is now validated on device:
  - do not push planning too early
  - do not stay locked forever once the user is ready

### New standing rule

When a bug fix changes stage control or text generation, do not close the work
until both of these are true on a real device:

1. early refine-only turns stay refine-only across at least one follow-up turn
2. later explicit willingness-to-plan can still release the lock cleanly
