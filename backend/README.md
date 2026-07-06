# ChatFlow Backend

Go + Gin backend for auth, tasks, chat history, coaching, ASR, and LLM proxy flows.

This README describes the current snapshot under:

```text
C:\Users\NPC\Desktop\ToDo-project-codex-mvp-impl\backend
```

The parent snapshot is not currently a git repository, so branch and remote state must be restored or initialized separately.

## Local Memory Mode

Use this for fast backend integration checks without Docker.

```powershell
Set-Location .\backend
Copy-Item .env.example .env
go run .\cmd\server
```

Recommended local settings:

```env
STORAGE_MODE=memory
SMS_MODE=mock
ASR_MODE=mock
LLM_MODE=mock
JWT_SECRET=DEV_ONLY_RANDOM_32_PLUS_CHARS_20260706
```

Memory mode clears users, refresh tokens, tasks, and chat history when the process restarts.

## MySQL / Redis Mode

Use this when you need persistence closer to the deployment shape.

```powershell
Set-Location .\backend
docker compose up -d
powershell -ExecutionPolicy Bypass -File .\scripts\migrate.ps1
go run .\cmd\server
```

Or use the helper:

```powershell
Set-Location .\backend
powershell -ExecutionPolicy Bypass -File .\scripts\dev-up.ps1
```

Set `.env` for persistent mode:

```env
STORAGE_MODE=mysql
MYSQL_DSN=...
REDIS_ADDR=...
```

## Auth

Protected endpoints require:

```http
Authorization: Bearer <accessToken>
```

Malformed values such as a bare token, `Bearer<token>`, or an empty bearer token must return `401`.

## ASR

Endpoints:

- `POST /v1/asr/transcribe`
- `GET /v1/asr/stream`

Modes:

- `ASR_MODE=mock`: no cloud call; useful for local app flow checks.
- `ASR_MODE=tencent`: Tencent ASR provider path. Requires Tencent credentials.

Tencent production rollout is not required for the current stabilization scope.

## SMS

Modes:

- `SMS_MODE=mock`: no real SMS. `SMS_MOCK_ECHO_CODE=1` may echo codes to logs for local development only.
- `SMS_MODE=aliyun`: Aliyun PNVS SMS verification.

Aliyun variables:

```env
ALIYUN_ACCESS_KEY_ID=
ALIYUN_ACCESS_KEY_SECRET=
ALIYUN_SMS_SIGN_NAME=
ALIYUN_SMS_TEMPLATE_CODE=
ALIYUN_SMS_REGION=
ALIYUN_PNVS_SCHEME_NAME=
```

Never commit real keys, SMS codes, access tokens, refresh tokens, full phone numbers, or cloud credentials.

## Data APIs

All endpoints below require `Authorization: Bearer <accessToken>`.

### Tasks

- `GET /v1/tasks`
- `POST /v1/tasks` body: `{ "title": "..." }`
- `PATCH /v1/tasks/:id` body: `{ "title"?: "...", "isDone"?: true|false }`
- `DELETE /v1/tasks/:id`

Validation rules:

- Empty PATCH body returns `400`.
- Empty title after trim returns `400`.
- Title over 255 characters returns `400`.

### Chat Messages

- `GET /v1/chat/messages?limit=200`
- `POST /v1/chat/messages` body: `{ "role": "user|assistant|system", "text": "...", "createdAt"?: RFC3339 }`
- `DELETE /v1/chat/messages`

Chat history limits should return the latest N messages in ascending display order for memory and MySQL stores.

## Verification

```powershell
Set-Location .\backend
go test ./...
```

At the time of this stabilization pass, Go was not available on PATH in the local shell, so this command still needs to be run in an environment with Go installed.

## Shared Demo / Production

Do not expose a naked public `http://<host>:8080` backend for real auth, refresh, ASR, or LLM flows.

Use TLS termination through a reverse proxy or managed load balancer:

```env
AUTH_BASE_URL=https://api.example.com
```

Port `8080` can remain internal behind the HTTPS reverse proxy.
