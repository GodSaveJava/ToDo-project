# ChatFlow / ToDo

ADHD-friendly voice chat + task assistant.

Current MVP direction: keep the existing light, paper-like, soft wabi-sabi UI direction. `PRD.md` is a historical blueprint, not the current visual direction.

## Snapshot Status

- Current directory: `C:\Users\NPC\Desktop\ToDo-project-codex-mvp-impl`
- Git status: local git repository initialized on branch `codex/mvp-stabilization`; no GitHub remote is configured yet. GitHub CLI is installed, but `gh auth status` reports no logged-in GitHub host.
- Source scope: Flutter app in `lib/`, Go backend in `backend/`, deployment notes in `docs/`.

## Modes

### Demo Mode

Use this when you want to run the app without a computer/backend service.

```env
DEMO_MODE=true
LLM_MODE=fake
ASR_MODE=system
AUTH_BASE_URL=http://127.0.0.1:8080
```

Notes:
- Demo mode should not require cloud keys, SMS credentials, or a reachable backend.
- Local/session-safe fallback behavior is for product demos and UI review, not production verification.

### Real Backend Integration Mode

Use this when the app should talk to the Go backend for auth, ASR, and proxy AI.

```env
DEMO_MODE=false
AUTH_BASE_URL=http://127.0.0.1:8080
LLM_MODE=proxy
ASR_MODE=cloud
```

For Android USB debugging against a local backend:

```powershell
& "$env:ANDROID_HOME\platform-tools\adb.exe" reverse tcp:8080 tcp:8080
```

The app can then reach the local backend through `http://127.0.0.1:8080`.

## Environment Matrix

### App `.env`

| Variable | Demo mode | Real backend mode | Notes |
| --- | --- | --- | --- |
| `DEMO_MODE` | `true` | `false` | Chooses local/demo fallbacks versus backend integration. |
| `AUTH_BASE_URL` | Local placeholder is OK | Backend base URL | Local dev can use `http://127.0.0.1:8080`; production/demo sharing should use HTTPS. |
| `LLM_MODE` | `fake` | `proxy` | App `proxy` means the app calls backend `POST /v1/chat/completions`; provider keys stay off-device. |
| `ASR_MODE` | `system` | `cloud` | App `cloud` means ASR goes through backend. |
| `LLM_API_KEY` | Empty | Empty for `proxy` | Only needed for app-side `direct`, which is not recommended for shared demos. |
| `LLM_BASE_URL` | Empty | Empty for `proxy` | Provider URL belongs in backend config when proxying. |

### Backend Provider `.env`

| Area | Variables | Local/dev value | Provider mode |
| --- | --- | --- | --- |
| Server | `PORT`, `JWT_SECRET`, `STORAGE_MODE` | `8080`, dev-only secret, `memory` | Use strong secrets and persistent storage outside local demos. |
| SMS | `SMS_MODE`, `SMS_MOCK_ECHO_CODE` | `mock`, `1` | `aliyun` plus Aliyun SMS/PNVS credentials. |
| ASR | `ASR_MODE` | `mock` or provider-specific local setting | `tencent` plus Tencent ASR credentials. |
| LLM | `LLM_MODE`, `DASHSCOPE_API_KEY`, `LLM_MODEL` | `mock` or `bailian` with test key | `bailian` / DashScope with provider key. |

Do not put real API keys, JWT secrets, SMS codes, phone numbers, database passwords, or cloud credentials in docs, screenshots, chat, or committed files.

## Startup Commands

Install Flutter dependencies:

```powershell
flutter pub get
```

Run the app:

```powershell
flutter run
```

Run the backend in memory mode:

```powershell
Set-Location .\backend
go run .\cmd\server
```

Run the backend with local MySQL/Redis helpers, if Docker Desktop is available:

```powershell
Set-Location .\backend
powershell -ExecutionPolicy Bypass -File .\scripts\dev-up.ps1
go run .\cmd\server
```

Health check:

```powershell
curl.exe http://127.0.0.1:8080/healthz
```

Verification commands:

```powershell
flutter analyze
flutter test
Set-Location .\backend
go test ./...
```

These are the commands to run for this snapshot. This README does not claim they passed unless a current run records that result.

Current verification result (2026-07-06):

- `gofmt -w .` in `backend/`: completed.
- `dart format lib test`: completed.
- `go test ./...` in `backend/`: passed.
- `flutter analyze`: passed with no issues.
- `flutter test`: passed.

## Production / Shared Demo Deployment

Use the production deployment files in `backend/`:

```bash
cd backend
cp .env.production.example .env.production
docker compose --env-file .env.production -f docker-compose.prod.yml up -d --build
```

For a phone-accessible demo or production build, put the backend behind a TLS reverse proxy such as Nginx, Caddy, or a managed load balancer:

```env
AUTH_BASE_URL=https://api.example.com
DEMO_MODE=false
```

Do not encourage public mobile clients to call a naked `http://<host>:8080` endpoint. Port `8080` can remain an internal/backend port behind the HTTPS reverse proxy.

## Security Notes

- Never commit `.env`, `.env.production`, or provider credential files.
- `.env.example` and `.env.*.example` may contain placeholder names only.
- Never paste full API keys, access tokens, SMS codes, or full phone numbers into logs or chat.
- If a secret may have leaked, rotate it immediately.
