# Spec: Conversational Coaching Loop

## Status
- Draft
- Owner: Codex
- Last updated: 2026-05-12

## Objective
把当前“语音转文字后直接分析并弹出任务面板”的流程，调整为“先对话、后入计划”的陪伴式闭环。

目标不是先做一个更聪明的任务提取器，而是先做一个更自然的推进器：

`用户说出来 -> AI接住并整理 -> AI给轻量建议 -> 用户决定是否加入计划 -> 面板确认 -> 入库`

这份文档作为后续该模块开发的唯一工作依据。后续实现优先服从本文档，而不是临时口头决策。

## Assumptions
1. 当前用户真正卡住的点，不是“没有任务列表”，而是“说出来之后没有被自然接住，也没有被带到下一步”。
2. 对 ADHD 场景来说，先对话再确认计划，比先自动拆任务再确认更自然。
3. 当前 MVP 先只做默认风格，不做复杂人设、奖励惩罚、done list 总结等扩展能力。
4. “诱饵任务”继续作为内部策略概念存在，但不作为对用户的显性概念出现；对用户统一呈现为“先从一个小动作开始”的建议。
5. AI 回复的内部结构需要稳定，但外部表达不能过度模板化。自然度优化属于后续明确阶段，不抢当前闭环优先级。

## Current State
当前已有能力：
- 语音识别与转写
- 聊天控制器与 AI 回复
- `POST /v1/coaching/analyze`
- 任务建议提取与确认面板
- 任务入库与本地持久化

当前主要问题：
- 语音输入后的第一反馈偏“解析系统”，不够像对话
- 任务面板出现过早，用户容易感到被安排
- AI 建议与任务面板像两套系统
- 诱饵/建议策略曾经偏机械

## Product Direction
产品定义：

> 这不是一个把语音自动转成待办的工具，而是一个通过对话帮助用户把“想做但做不动”的事情，逐步整理成可以开始的计划的 AI 陪伴助手。

核心原则：
- 聊天区负责“想清楚”
- 计划面板负责“定下来”
- AI 先给建议，不先给正式任务
- 只有用户确认后，任务才进入计划

## Scope
### In Scope Now
- 语音输入后先展示 AI 首轮回复
- 首轮回复包含：接住、提炼、建议、确认
- 用户可通过固定动作继续推进对话
- 用户确认后才生成计划草稿面板
- 面板内容优先复用聊天里已经给出的建议

### Explicitly Out of Scope For MVP
- 多人格切换
- 用户自定义 AI 人设
- 奖励/惩罚机制
- done list 自动总结
- 复杂情绪识别体系
- 多轮自动追问树
- 对用户显式展示“诱饵任务”概念

### Later Optimization Pool
- AI 回复去模板化与自然度提升
- 用户可切换 AI 说话风格
- 用户自行设定 AI 人设
- 更丰富的鼓励、奖励、惩罚、done list 总结

## Success Criteria
1. 用户语音输入后，第一眼看到的是 AI 回复，不是任务面板。
2. AI 每轮都稳定完成：理解当前状态、提炼主目标、给出 2-3 条建议、询问是否加入计划。
3. 用户在 1-2 轮交互内，能够把模糊表达收束成可确认的计划草稿。
4. 计划草稿的内容和上一轮 AI 建议一致，不像两套独立系统。
5. 模糊任务域不强插无关建议；明确任务域时才给具体启动建议。
6. 默认风格让用户感受到“被理解并被轻轻推着走”，而不是“被系统自动分类”。

## Commands
App:
- `flutter pub get`
- `flutter run`
- `flutter analyze`
- `flutter test`

Backend:
- `cd backend`
- `go run .\cmd\server`
- `go test ./...`

Targeted checks likely needed during implementation:
- `flutter test test/chat_task_suggestions_test.dart test/task_extraction_engine_test.dart test/coaching_rule_engine_test.dart`
- `go test ./internal/coaching ./internal/server`

## Project Structure
Frontend entry points likely touched:
- `lib/features/voice/voice_screen.dart`
- `lib/features/chat/chat_controller.dart`
- `lib/features/chat/coaching_api.dart`
- `lib/features/tasks/task_extraction_engine.dart`
- `lib/features/tasks/task_controller.dart`

Backend entry points likely touched:
- `backend/internal/coaching/handler.go`
- `backend/internal/coaching/service.go`
- `backend/internal/llm/service.go`

Tests likely touched:
- `test/chat_task_suggestions_test.dart`
- `test/task_extraction_engine_test.dart`
- `test/coaching_rule_engine_test.dart`
- `backend/internal/coaching/service_test.go`
- `backend/internal/coaching/handler_integration_test.go`

Docs:
- `docs/conversational_coaching_plan.md`

## Code Style
Implementation should prefer:
- Stable data contracts over loose prompt-only coupling
- Thin UI orchestration in Flutter screens
- Conversation decisions centralized in controller/service layers
- Reuse of existing task suggestion types when possible
- Small vertical slices with tests per slice

Avoid:
- Building a second parallel conversation state machine in the UI only
- Re-generating plan suggestions from scratch after the chat already showed them
- Letting prompt text become the only source of business rules

## Testing Strategy
Frontend:
- Unit/widget-level tests for reply-to-plan flow decisions
- Regression tests for “cloud reply shown first” and “plan only after confirm”

Backend:
- Service tests for response contract and suggestion sanitation
- Handler integration tests for new analyze/confirm flow payloads if API changes

Manual:
- Voice input -> AI reply appears before plan
- Clicking `加入计划` opens a plan draft aligned with the reply
- Clicking `改轻一点` yields smaller steps, not just paraphrase
- Clicking `不是这个意思` replaces the inferred goal
- Clicking `继续聊` keeps chat-first mode without forcing a plan

## Boundaries
- Always:
  - Keep the chat-first loop intact
  - Prefer reusing current types/endpoints unless they clearly block the flow
  - Add regression coverage for new behavior
  - Preserve existing user data unless explicitly migrating it
- Ask first:
  - Any API contract break affecting existing app versions
  - Any schema/storage change for storing conversation state
  - Any major UI navigation rewrite
- Never:
  - Revert unrelated dirty worktree changes
  - Reintroduce generic fallback suggestions unrelated to task context
  - Ship personality customization ahead of the core loop

## Target User Flow
### Core Loop
1. User records voice input.
2. ASR returns transcript.
3. Transcript appears in chat as the user's message.
4. AI returns a reply in chat, not a plan sheet.
5. Reply contains:
   - one sentence that emotionally/behaviorally “receives” the user
   - one sentence that states the inferred current goal
   - two or three lightweight suggestions
   - one confirmation question
6. User chooses one of:
   - `加入计划`
   - `改轻一点`
   - `不是这个意思`
   - `继续聊`
7. Only `加入计划` opens the plan draft sheet.
8. User edits/confirms the draft.
9. Tasks are persisted.
10. AI sends one short closing message.

### Why This Loop
- It reduces the feeling of being judged or auto-managed.
- It makes the plan feel co-authored.
- It gives the user a chance to correct direction before anything becomes a task.

## Conversation State Machine
### States
- `idle`
- `voice_captured`
- `assistant_thinking`
- `assistant_reply_shown`
- `awaiting_choice`
- `refining`
- `plan_draft_shown`
- `plan_confirmed`

### State Rules
- `assistant_reply_shown` must occur before any plan draft is shown.
- `awaiting_choice` must offer the four canonical actions.
- `plan_draft_shown` can only be entered from `加入计划`.
- `refining` must preserve context from the prior turn.
- `plan_confirmed` should emit a short chat closing message.

## AI Reply Contract
### Reply Responsibilities
Each first reply must do four jobs:
1. Receive the user's current state
2. Name the current goal
3. Suggest the next 2-3 useful steps
4. Ask whether to join the plan or keep adjusting

### Reply Constraints
- Keep total length close to one mobile screen
- Prefer short paragraphs or short flat bullets
- Suggestions are “start here” suggestions, not final outcomes
- Avoid empty encouragement:
  - “加油”
  - “别拖延”
  - “你可以的”
- Avoid oversized goals:
  - “完成报告”
  - “做完整个PPT”

### Naturalness Requirement
Internal structure may remain stable. External expression must not become visibly robotic.

Implementation note:
- Structure is stable now.
- Expression diversification is a later optimization track.
- During MVP, avoid hard-coding one exact sentence template for all turns.

## User Action Semantics
### `加入计划`
Meaning:
- user accepts the current direction

System behavior:
- convert current suggestions into draft tasks
- open plan draft sheet
- do not independently regenerate a brand-new task set if avoidable

### `改轻一点`
Meaning:
- direction is correct but still feels heavy

System behavior:
- preserve main goal
- shrink suggestions one level smaller
- keep 2-3 items max

### `不是这个意思`
Meaning:
- AI misunderstood the user’s real goal

System behavior:
- revise inferred goal first
- replace prior suggestion set

### `继续聊`
Meaning:
- user wants more support before planning

System behavior:
- keep the interaction in chat mode
- continue toward clarity, not endless free chat

## Suggestion Rules
1. First suggestion should be the easiest viable start.
2. Maximum 3 suggestions per turn.
3. Suggestions must stay in the same task context as the current goal.
4. Suggestions can be starter-like, but should not look random or manipulative.
5. Unknown domain should prefer no auto-bait over generic filler.
6. Known domain may use tailored starter suggestions.

## Plan Draft Rules
1. Draft content should come primarily from the last assistant reply.
2. Draft may include:
   - one summary task for the current goal
   - two or three executable next steps
3. User must still be able to edit, deselect, or delete items.
4. Draft creation should feel like “整理成计划”, not “重新分析一遍”.

## API / Contract Direction
Preferred direction:
- keep ASR as-is
- evolve coaching analysis from pure suggestion extraction toward conversation reply payloads

Desired response shape for the chat-first loop:
```json
{
  "reply": {
    "receive": "...",
    "goal": "...",
    "suggestions": [
      {"title": "...", "kind": "mainline|starter|recovery"}
    ],
    "question": "..."
  },
  "actions": ["join_plan", "make_lighter", "wrong_goal", "keep_talking"]
}
```

Notes:
- exact wire contract may evolve
- but chat reply and plan suggestions should come from one unified analysis result

## Implementation Plan
### Phase 0: Preserve Current Baseline
- [ ] Keep existing ASR, chat, analyze, and task persistence working
  - Acceptance: current voice/text/chat/task flows still run before the refactor starts
  - Verify: `flutter test` and `go test ./...`
  - Files: existing only

### Phase 1: Introduce Chat-First Reply Model
- [ ] Add a conversation reply model shared by frontend and backend
  - Acceptance: a reply can carry `receive`, `goal`, `suggestions`, `question`, and `actions`
  - Verify: backend and frontend tests for serialization/parsing
  - Files: `backend/internal/coaching/*`, `lib/features/chat/coaching_api.dart`

- [ ] Update backend coaching service to produce unified chat-first analysis output
  - Acceptance: backend returns one coherent analysis result instead of “suggestions-only thinking”
  - Verify: `go test ./internal/coaching ./internal/server`
  - Files: `backend/internal/coaching/service.go`, `handler.go`, tests

### Checkpoint A
- [ ] Backend contract is stable and reviewed
- [ ] No generic filler suggestions reintroduced

### Phase 2: Show AI Reply Before Plan
- [ ] Change voice/chat flow so transcript becomes a chat message and AI reply is rendered first
  - Acceptance: after voice input, users see chat reply before any plan UI
  - Verify: targeted Flutter tests + manual run
  - Files: `lib/features/voice/voice_screen.dart`, `lib/features/chat/chat_controller.dart`

- [ ] Add the four canonical user actions in chat UI
  - Acceptance: `加入计划 / 改轻一点 / 不是这个意思 / 继续聊` are visible and wired
  - Verify: widget/manual checks
  - Files: `voice_screen.dart` or new shared chat widgets

### Checkpoint B
- [ ] Chat-first loop works end-to-end without opening the plan automatically
- [ ] At least one manual voice flow confirms the new behavior

### Phase 3: Build Refine Paths
- [ ] Implement `改轻一点` behavior
  - Acceptance: suggestions become smaller and easier, not just rephrased
  - Verify: regression tests around shrinking behavior
  - Files: coaching service + chat controller + tests

- [ ] Implement `不是这个意思` behavior
  - Acceptance: prior goal can be replaced cleanly
  - Verify: regression tests for goal correction
  - Files: coaching service + controller + tests

- [ ] Implement `继续聊` behavior
  - Acceptance: user can stay in chat mode without being forced into a plan
  - Verify: manual and controller tests
  - Files: controller/UI/tests

### Checkpoint C
- [ ] One- and two-round conversational loops feel coherent
- [ ] No duplicate or conflicting suggestion sets appear

### Phase 4: Convert Reply Suggestions Into Draft Plan
- [ ] Make `加入计划` open a draft seeded from the latest reply suggestions
  - Acceptance: draft content matches the just-shown reply
  - Verify: frontend tests and manual checks
  - Files: `voice_screen.dart`, task draft builders, tests

- [ ] Keep edit/deselect/delete behavior in the draft sheet
  - Acceptance: existing affordances still work
  - Verify: widget/manual checks
  - Files: existing plan sheet code

- [ ] Add short closing assistant message after confirm
  - Acceptance: user gets a concise chat-based closure
  - Verify: manual chat flow
  - Files: chat controller/UI

### Checkpoint D
- [ ] Full loop works:
  - voice
  - AI reply
  - user choice
  - draft plan
  - confirm
  - closing message

### Phase 5: Stabilize Tone Without Over-Templating
- [ ] Reduce visibly repeated phrasings while preserving reply structure
  - Acceptance: replies are not all identical in wording
  - Verify: prompt review + manual sampling
  - Files: prompt builder / coaching service / tests as needed

This phase is still part of the core module polish, but only after the loop itself is reliable.

## Risks and Mitigations
| Risk | Impact | Mitigation |
|------|--------|------------|
| Chat feels too scripted | High | Stabilize structure but vary phrasing later; avoid hard-coded single sentence patterns |
| Reply and plan diverge | High | Seed plan from latest reply suggestions instead of re-analysis |
| Too many actions confuse users | Medium | Fix to four actions in MVP and avoid extra controls |
| Backend contract churn | Medium | Introduce one unified analysis payload early and test it |
| User keeps chatting forever with no closure | Medium | `继续聊` still must converge toward planning or clarity |

## Open Questions
1. Whether the four actions should be buttons, chips, or inline quick replies in the first UI pass.
2. Whether `voice_screen` should remain the main orchestration point, or if the logic should move into a more unified chat screen flow.
3. Whether conversation refinement context should be stored only in memory or also persisted for session continuity.

## Default Execution Order For Future Work
When resuming development on this module, follow this order unless a new explicit decision overrides it:
1. Backend reply contract
2. Frontend chat-first rendering
3. Four action flows
4. Plan draft seeding from reply
5. Closing message
6. Naturalness polish
7. Only later: style switching / custom persona / richer reinforcement systems

## Non-Negotiable Rule For This Module
If a future change improves personality but weakens the core closure:
- understanding the user
- suggesting a start
- confirming before planning

then that change is wrong for this stage and should be deferred.
