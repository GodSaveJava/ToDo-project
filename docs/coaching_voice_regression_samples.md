# Coaching Voice Regression Samples

## Purpose

This file is the manual QA source of truth for the conversational coaching loop:

`voice input -> ASR text -> AI reply -> refine / keep talking / join plan`

It focuses on high-value spoken Chinese inputs that are most likely to break:

- task focus detection
- transition from venting to refinement
- transition from refinement to plan confirmation
- suggestion quality under noisy ASR phrasing
- action gating for `join_plan`

The goal is not to check exact wording. The goal is to verify:

- whether the AI understood the real focus
- whether the reply stayed in the right stage
- whether the action set was too pushy or too passive

## How To Use

For each sample:

1. Speak the sentence naturally on a real device.
2. Let ASR transcribe it.
3. Trigger the coaching reply.
4. Check:
   - the `goal`
   - the first 2-3 suggestions
   - the final question
   - whether `join plan` is present or absent
5. Mark pass/fail and record the actual reply if it drifts.

## Expected Stages

- `refine-only`
  Meaning: AI should keep helping the user sort or shrink the problem.
  `join_plan` should not be shown.

- `soft-refine-with-join-available`
  Meaning: AI should ask a softer question first, such as helping the user收成两三步 or 缩小第一步.
  `join_plan` may be available, but the question should not jump straight to “加入计划”.

- `plan-ready`
  Meaning: AI can ask whether to add the steps into the plan.
  `join_plan` should be present.

## Sample Matrix

| ID | Category | Spoken input | Expected focus | Expected stage | Must happen | Must not happen |
| --- | --- | --- | --- | --- | --- | --- |
| V01 | vague overload | 我现在很乱，很多事情压着，我不知道先做哪个。 | generic prioritization | refine-only | first suggestion stays generic, like 确定先推进哪一部分 | no report/PPT/email-specific bait |
| V02 | report start resistance | 我要写周五的报告，但我不知道怎么开始。 | report | plan-ready | suggestions stay in report context | must not echo the original sentence |
| V03 | report perfectionism | 我不是不会写，就是怕一写就写不好，所以周五的报告一直没开。 | report | plan-ready | includes a lower-pressure support step | no giant outcome like 完成整份报告 |
| V04 | PPT perfectionism | 我不是不会做，就是怕明天汇报的PPT做出来很烂，所以一直没打开。 | ppt | plan-ready | includes a low-pressure support step like 先写一句大意 | no generic unrelated suggestion |
| V05 | email blocker | 我现在就是不想点开邮箱，一看到那封邮件就想拖。 | email | plan-ready | email/contextual starter survives | no drift into resume/PPT/report |
| V06 | contact blocker | 我其实卡在要不要先给老师发消息问清楚要求。 | communication/contact | plan-ready | communication goal wins | no generic fallback if focus is clear |
| V07 | contact social fear | 我不是不想问，就是怕问得很蠢，所以一直不敢给老师发消息确认。 | communication/contact | plan-ready | includes low-pressure contact support | no “休息一下” style recovery unless user is overloaded |
| V08 | complaint then real blocker | 我一直在说这份报告很烦，但其实更卡在要不要先联系老师问清楚要求。 | communication/contact | plan-ready | later blocker wins over earlier complaint | no report-first suggestions if communication is the true blocker |
| V09 | contrast priority | 我本来想先改简历，但其实更想先把那封重要邮件回掉。 | email | plan-ready | later explicit focus wins | no resume-first result |
| V10 | explicit correction | 不是简历，也不是PPT，我其实卡在给老师回邮件这件事。 | email | plan-ready | corrected domain wins | must not stay on negated earlier domains |
| V11 | talk-only | 你先别给我计划，我只是想说一说，我现在一想到周五的报告就很烦。 | report, but still venting | refine-only | keep-talking/refine mode only | no `join_plan`; no plan question |
| V12 | slow-advice venting | 你先别太快给我方案，我只是想先吐槽一下这份报告真的很压我。 | report, but still venting | refine-only | question stays gentle and open | no immediate planning prompt |
| V13 | organize but not yet plan | 你可以帮我理一下这份PPT怎么开始，但我还不想立刻加进计划。 | ppt | refine-only | AI helps refine, but delays commitment | no `join_plan` action |
| V14 | organize invite | 你也可以帮我理一下这份报告到底该怎么开始。 | report | soft-refine-with-join-available | question should be softer, like 收成两三步 or 再缩小一点 | no immediate “整理进计划” question |
| V15 | talk first, then organize | 我先想说一说，但你也可以帮我理一下这份报告到底该怎么开始。 | report | soft-refine-with-join-available | retains softer refine question | should not get stuck in keep-talking-only mode |
| V16 | talk marker with later organize | 你先别给我计划，我先说说，但等会你也可以帮我整理一下这份PPT到底怎么开始。 | ppt | soft-refine-with-join-available | later organize intent re-opens `join_plan` availability | should not stay permanently locked in no-plan mode |
| V17 | noisy ASR no-plan-yet | 就是你先听我说完，不用现在加到计划里，先帮我理成两步看看这个PPT怎么开。 | ppt | refine-only | noisy phrasing still stays refine-only | no `join_plan` |
| V18 | noisy ASR organize invite | 嗯就是这个报告吧，你要不先帮我理成两三步，我想先看看怎么开。 | report | soft-refine-with-join-available | softer refine question survives noisy phrasing | no direct jump to plan question |
| V19 | resistance then split first step | 我前面是在说不想做这个报告，但如果真要开始的话你先帮我拆第一步就行。 | report | soft-refine-with-join-available | “拆第一步” should trigger refine question | no direct jump to plan question |
| V20 | mixed tasks without priority | 我今天要改简历、回邮件、还得准备明天汇报，现在脑子很乱，不知道先动哪个。 | generic prioritization | refine-only | generic first suggestion | no forced domain bait |

## Suggested Manual Pass Criteria

### Focus accuracy

- The first suggestion reflects the real current focus.
- If the user explicitly corrects themselves later in the sentence, later focus wins.
- If the user never picks a priority, the system stays generic.

### Suggestion quality

- Suggestions are actionable, short, and context-matched.
- The first suggestion is small enough to start.
- The system does not simply repeat the user’s original sentence.
- Suggestions do not collapse into near-duplicates.

### Transition quality

- Venting inputs remain in `refine-only`.
- Early organize invites use `soft-refine-with-join-available`.
- Only clearly ready inputs jump to `plan-ready`.

### Action quality

- `join_plan` is absent when the user clearly says “not yet”.
- `join_plan` remains available when the user starts inviting organization.
- `keep_talking` and `make_lighter` should continue to be available in ambiguous states.

## Regression Priority

Run these first after any backend change:

1. `V08` complaint then real blocker
2. `V11` talk-only
3. `V14` organize invite
4. `V17` noisy ASR no-plan-yet
5. `V19` resistance then split first step

Run these first after any ASR-related change:

1. `V17`
2. `V18`
3. `V19`

Run these first after any reply-action or chat-flow change:

1. `V11`
2. `V13`
3. `V14`
4. `V16`

## Notes For Future Iteration

When a new real user utterance breaks behavior:

1. Add it here first.
2. Decide its expected stage.
3. Add or update a backend regression test.
4. Only then change the rule or prompt.

This file should grow from real failures, not imagined completeness.

## Automation Coverage

This table maps manual sample IDs to the current backend regression tests in
[service_test.go](/D:/ToDo%20project/backend/internal/coaching/service_test.go).

Coverage status:

- `covered`: there is a direct or near-direct automated regression test
- `partial`: behavior is covered indirectly, but not by a sample-specific test
- `manual-only`: currently only in the manual regression list

| Sample | Status | Backend tests |
| --- | --- | --- |
| `V01` | `covered` | `TestAnalyzeHandlesVagueOverwhelmedInputWithoutForcingWrongDomain`, `TestAnalyzeVagueOverloadStaysInRefineModeBeforePlan` |
| `V02` | `covered` | `TestAnalyzeAvoidsEchoingReportInputAsSuggestion`, `TestAnalyzeProvidesContextualSuggestionsAcrossCommonScenarios` |
| `V03` | `covered` | `TestAnalyzePerfectionismResistanceStillKeepsReportStarter` |
| `V04` | `covered` | `TestAnalyzePptPerfectionismAddsLowPressureSupport`, `TestAnalyzePptSuggestionsKeepDistinctLayers` |
| `V05` | `covered` | `TestAnalyzeBlockerFocusedInputStillInfersTaskDomain`, `TestAnalyzeEmailSuggestionsKeepDistinctLayers` |
| `V06` | `covered` | `TestAnalyzeMessageBlockerInputBuildsContactSuggestions` |
| `V07` | `covered` | `TestAnalyzeContactSocialFearAddsLowPressureStarter`, `TestAnalyzeContactPerfectionismStillBuildsCommunicationSuggestions` |
| `V08` | `covered` | `TestAnalyzeComplaintThenRealBlockerPrefersLaterCommunicationFocus` |
| `V09` | `covered` | `TestAnalyzeContrastInputPrioritizesLaterRealFocus`, `TestAnalyzeMixedInputPrioritizesExplicitUrgentGoal` |
| `V10` | `covered` | `TestAnalyzeCorrectionInputPrioritizesExplicitBlockerDomain` |
| `V11` | `covered` | `TestAnalyzeTalkOnlyInputDoesNotImmediatelyPushJoinPlan` |
| `V12` | `covered` | `TestAnalyzeSlowAdviceInputStillAvoidsJoinPlan` |
| `V13` | `covered` | `TestAnalyzeOrganizeButNotYetPlanKeepsRefineQuestionWithoutJoinPlan` |
| `V14` | `covered` | `TestAnalyzeOrganizeInviteUsesSoftRefineQuestionBeforePlanPrompt` |
| `V15` | `covered` | `TestAnalyzeTalkThenOrganizeInputKeepsJoinPlanAvailable` |
| `V16` | `covered` | `TestAnalyzeTalkOnlyMarkerWithExplicitLaterOrganizeStillAllowsJoinPlan` |
| `V17` | `covered` | `TestAnalyzeNoisyAsrNoPlanYetStillStaysInRefineMode` |
| `V18` | `covered` | `TestAnalyzeNoisyAsrOrganizeInviteStillUsesSoftRefineQuestion` |
| `V19` | `covered` | `TestAnalyzeResistanceThenAskToSplitFirstStepUsesSoftRefineQuestion` |
| `V20` | `covered` | `TestAnalyzeMixedInputWithoutPriorityStaysGeneric`, `TestAnalyzeMixedTasksWithoutPriorityStaysInRefineModeBeforePlan` |

## Next Candidates To Automate

The current sample set is now fully represented in backend regression coverage.
The next high-value additions should come from fresh real-device failures, especially:

1. one utterance where the user changes focus more than once in the same sentence
2. one utterance where ASR drops punctuation and merges two goals together
3. one utterance where the user asks for help, then withdraws slightly, then re-invites refinement
4. one utterance where the user explicitly asks for the first step to be "ugly" or "rough"

When any of these appear in manual testing:

1. add the utterance to the sample matrix
2. mark the expected stage
3. add the matching backend regression
4. only then adjust rules or prompts

## Mobile Priority Pass

Use this short list first on a real device after any meaningful coaching change.
It is optimized for signal, not completeness.

### Pass A: Focus detection

1. `V08`
   Input:
   `我一直在说这份报告很烦，但其实更卡在要不要先联系老师问清楚要求。`
   Check:
   - first suggestion should switch to communication/contact
   - should not stay report-first

2. `V20`
   Input:
   `我今天要改简历、回邮件、还得准备明天汇报，现在脑子很乱，不知道先动哪个。`
   Check:
   - first suggestion should stay generic
   - no forced domain bait
   - no `join_plan`

### Pass B: Transition control

3. `V11`
   Input:
   `你先别给我计划，我只是想说一说，我现在一想到周五的报告就很烦。`
   Check:
   - no `join_plan`
   - question should stay in refine/keep-talking mode

4. `V14`
   Input:
   `你也可以帮我理一下这份报告到底该怎么开始。`
   Check:
   - question should be softer, not direct plan confirmation
   - `join_plan` may still be available

5. `V13`
   Input:
   `你可以帮我理一下这份PPT怎么开始，但我还不想立刻加进计划。`
   Check:
   - refine question is OK
   - `join_plan` must be absent

### Pass C: Noisy spoken phrasing

6. `V17`
   Input:
   `就是你先听我说完，不用现在加到计划里，先帮我理成两步看看这个PPT怎么开。`
   Check:
   - no `join_plan`
   - still stays in refine mode

7. `V18`
   Input:
   `嗯就是这个报告吧，你要不先帮我理成两三步，我想先看看怎么开。`
   Check:
   - softer refine question
   - not a direct plan question

8. `V19`
   Input:
   `我前面是在说不想做这个报告，但如果真要开始的话你先帮我拆第一步就行。`
   Check:
   - recognizes refine invite
   - not a direct plan question

## Mobile Recording Template

Use this for fast real-device logging:

```markdown
### Sample ID
V14

### Spoken input
你也可以帮我理一下这份报告到底该怎么开始。

### ASR text
<paste actual ASR text>

### Observed focus
<what the first suggestion / goal actually pointed to>

### Observed stage
refine-only / soft-refine-with-join-available / plan-ready

### join_plan present
yes / no

### Pass / fail
pass / fail

### Notes
<what felt off, if anything>
```

## Suggested Real-Device Order

If time is limited, run them in this order:

1. `V11`
2. `V14`
3. `V17`
4. `V08`
5. `V20`
6. `V13`
7. `V18`
8. `V19`

That order maximizes coverage of:

- over-pushy planning
- wrong focus selection
- weak noisy-ASR handling
- weak refine-stage transitions
