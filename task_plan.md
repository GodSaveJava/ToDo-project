# ChatFlow MVP Stabilization Plan

## Goal

Bring this snapshot to a safer collaborative and demo-ready state without broad product redesign. The current directory is treated as a stabilization snapshot because it is not a git repository at the start of this work.

## Global Constraints

- Keep the current light paper / wabi-sabi visual direction; do not return to the historical dark gradient PRD direction.
- Avoid broad refactors in `backend/internal/coaching`; use targeted fixes only.
- Do not add new product systems such as rewards, personality, calendar, or multi-device sync.
- Backend response fields remain authoritative for coaching semantics: `stage`, `actions`, `focusGoal`, `focusDomain`, and panel copy.
- Do not document or encourage real auth, refresh, ASR, or LLM flows over public plain HTTP.
- Do not commit `.env`, real secrets, phone numbers, SMS codes, or cloud credentials.
- If no git remote exists, document that status; do not invent or claim a private GitHub remote.
- ASR scope is mock/backend cloud path stability. Full Tencent cloud rollout is out of scope.
- Cloud task sync is out of scope. Until it exists, backend empty done summaries must not overwrite real local completed-task state.

## Phases

1. [completed] Project tracking and context recovery
   - Create `task_plan.md`, `findings.md`, and `progress.md`.
   - Record current non-git snapshot status and unavailable local toolchain if confirmed.

2. [completed] Backend safety and API contract
   - Enforce strong non-default `JWT_SECRET`.
   - Centralize strict `Authorization: Bearer <token>` parsing for protected endpoints.
   - Align task update validation across memory and MySQL: empty PATCH, blank title, and title length > 255.
   - Make chat history limit return latest N messages in ascending display order for memory and MySQL.
   - Ensure `planLocked=true` does not expose `join_plan` or plan-locking hints.
   - Add or adjust backend tests for the above.

3. [completed] Flutter persistence and voice loop
   - Serialize local chat/task saves so older snapshots cannot overwrite newer state.
   - Prefer local done summaries while task cloud sync is not implemented.
   - Wire ASR final text into chat and AI reply path.
   - Make Voice page button semantics explicit: send only vs send and organize/reply.
   - Replace misleading chat send microphone icon unless it is a real voice entry.
   - Clean temporary PCM files written by cloud ASR fallback.
   - Add or adjust Flutter tests where practical.

4. [completed] Documentation and deployment guidance
   - Mark `PRD.md` as a historical blueprint.
   - Update README and handoff docs with current directory, git status, startup and verification commands.
   - Clearly distinguish Demo mode from real backend integration mode.
   - Document App-mode vs Backend-provider LLM/ASR environment variables.
   - Replace or mark old `D:\ToDo project` paths as historical.
   - Remove or qualify references to missing design preview files or unverified test results.

5. [completed-with-environment-blockers] Verification and closure
   - Run `go test ./...` if Go is available.
   - Run `flutter analyze` and `flutter test` if Flutter is available.
   - Record unavailable tooling as an environment blocker.
   - Provide final file-level summary and remaining manual actions: private GitHub remote, HTTPS reverse proxy, and real deployment validation.

## Team Workflow Mapping

- Product / PM: preserve scope boundaries and acceptance criteria.
- Backend / Security: auth, JWT, API validation, coaching contract.
- Mobile: local persistence, done summary, voice/chat UX.
- QA: test coverage and verification evidence.
- DevOps / SRE: deployment safety notes, HTTPS and reverse proxy documentation.
- Technical Writing: README, PRD, handoff cleanup.
