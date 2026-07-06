# ChatFlow MVP Stabilization Findings

## Starting Context

- Workspace: `C:\Users\NPC\Desktop\ToDo-project-codex-mvp-impl`
- Start state: not a valid git repository (`git status` reported `fatal: not a git repository` because `.git` was empty/invalid).
- Current state: local git repository initialized on `codex/mvp-stabilization`; `origin` is configured as `https://github.com/GodSaveJava/ToDo-project.git`, and the branch tracks `origin/codex/mvp-stabilization`.

## Prior Review Evidence To Recheck During Implementation

- Public HTTP examples were previously identified in deployment/handoff docs.
- Backend auth parsing appeared duplicated across ASR, auth, coaching, data, and LLM handlers.
- Backend config previously only required a non-empty JWT secret, which is insufficient for demo/production safety.
- Task update validation differed between memory and MySQL stores, and the MySQL schema limits title to 255 characters.
- MySQL chat history limit previously looked like earliest N instead of latest N; memory returned latest N.
- Flutter task/chat local persistence previously used non-awaited saves that could allow old snapshots to overwrite newer state.
- Done summary currently risks reading backend task state while real task completion lives locally.
- Voice final transcript wiring, Voice button semantics, chat send icon, and cloud ASR temp-file cleanup need source-level fixes.
- `PRD.md` has historical dark UI direction and should not govern current light paper-style UI.

## Workflow Document Mapping

The referenced engineering workflow document emphasizes small product-domain teams plus platform capability centers, with quality, security, DevOps, SRE, documentation, and PM operating as explicit interfaces. This stabilization round applies that as a lightweight RACI rather than introducing heavy process.

## Closure Findings

- Implementation is present in the snapshot. Local git has been initialized, `origin` has been configured, and `codex/mvp-stabilization` has been pushed to GitHub. Collaboration acceptance now depends on normal repository access and follow-up CI/deployment setup.
- Local verification is no longer blocked: Go, Flutter, and Dart were restored on PATH for this environment.
- During final review, several backend Go files contained encoding-damaged string literals that would block compilation. The affected auth/LLM/coaching files were repaired with ASCII-safe strings and Unicode-escaped keyword matching to avoid reintroducing Windows encoding corruption.
- Final backend review found no blocking source issue after implementation. A residual risk where `planLocked=true` could still accept LLM-generated reply text was fixed by keeping local refine-only reply text while plan lock is active.
- Final mobile review found two blockers and one reliability risk:
  - ASR final text was auto-sent to Chat/AI while the Voice page still offered duplicate send buttons for the same transcript.
  - task mutations returned before local persistence completed, leaving a short crash/restart loss window after rapid task changes.
  - final-text handoff to Chat was fire-and-forget from the voice service boundary.
  These were fixed in the snapshot: auto-submitted transcripts are now marked as already sent, task/chat mutations await persistence on key paths, and voice final-text callbacks are awaitable.
- A Node-based UTF-8 source scan reports no odd single-quote lines across Dart files under `lib` and `test`. PowerShell `Get-Content` can display Chinese source as mojibake on this machine; use UTF-8-aware tools when inspecting text.
- The only remaining stale-reference scan hits are intentionally historical/qualified notes:
  - `task_plan.md` contains the acceptance item describing old `D:\ToDo project` paths.
  - `docs/coaching_refactor_plan.md` explicitly says `design_preview_all_pages.html` is historical and missing from this snapshot.

## Verification Evidence

- `gofmt -w .` in `backend/`: completed.
- `dart format lib test`: completed.
- `go test ./...`: passed.
- `flutter analyze`: passed with no issues.
- `flutter test`: passed.
