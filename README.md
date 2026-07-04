# ChatFlow / ToDo

ADHD-friendly voice chat + task assistant.

Current MVP focuses on:
- SMS login
- Voice/text to chat
- AI reply and task suggestion extraction
- Reward overlay on task completion
- Local persistence scoped by `userId`

## Stack
- App: Flutter
- Backend: Go + Gin
- SMS: Aliyun PNVS
- ASR: Tencent Cloud ASR
- LLM: Bailian / DashScope `qwen-plus-character`

## Coding context
This repo prefers using Context Hub to check official docs and coding standards before integrating third-party APIs.

Recommended commands:
```bash
npm install -g @aisuite/chub
chub search dashscope
chub search flutter
```

If Context Hub cannot cover a dependency, record the official source in `docs/context_hub_audit.md`.

## Run the app
1. Copy [`.env.example`](</D:/ToDo project/.env.example>) to `.env`
2. Install dependencies:
```bash
flutter pub get
```
3. Run:
```bash
flutter run
```

For Android USB debugging, reverse the backend port:
```powershell
& "$env:ANDROID_HOME\platform-tools\adb.exe" reverse tcp:8080 tcp:8080
```

The app will then access the backend at `http://127.0.0.1:8080`.

## App `.env` essentials
Recommended Flutter-side config:
```env
LLM_MODE=proxy
AUTH_BASE_URL=http://127.0.0.1:8080
ASR_MODE=cloud
```

Notes:
- `LLM_MODE=proxy`: the app does not carry the LLM provider key
- AI requests go to your backend `POST /v1/chat/completions`
- Authentication, ASR, and proxy AI all share `AUTH_BASE_URL`
- For Alibaba Cloud deployment, set `AUTH_BASE_URL` to your ECS public IP or domain
  (for example: `http://<your-ecs-ip-or-domain>:8080`)

## Run the backend
Backend root: [backend](</D:/ToDo project/backend>)

### Option A: memory mode
Suitable for quick local debugging.

1. Copy [`.env.example`](</D:/ToDo project/backend/.env.example>) to `backend/.env`
2. Start:
```powershell
cd "D:\ToDo project\backend"
go run .\cmd\server
```

### Option B: MySQL + Redis mode
Suitable for persistent login and later multi-device sync work.

1. Start Docker Desktop
2. Run:
```powershell
cd "D:\ToDo project\backend"
powershell -ExecutionPolicy Bypass -File .\scripts\dev-up.ps1
go run .\cmd\server
```

Health check:
```powershell
curl.exe http://127.0.0.1:8080/healthz
```

### Option C: Alibaba Cloud ECS

Use the production deployment files in `backend/`:

```bash
cd backend
cp .env.production.example .env.production
docker compose --env-file .env.production -f docker-compose.prod.yml up -d --build
```

Then point the Flutter app to the ECS public address:

```env
AUTH_BASE_URL=http://<your-ecs-ip-or-domain>:8080
DEMO_MODE=false
```

## Backend `.env` essentials

### Minimum auth config
```env
JWT_SECRET=change_me_dev_only
PORT=8080
STORAGE_MODE=memory
```

### SMS login
Mock mode:
```env
SMS_MODE=mock
SMS_MOCK_ECHO_CODE=1
```

Aliyun PNVS mode:
```env
SMS_MODE=aliyun
ALIYUN_ACCESS_KEY_ID=
ALIYUN_ACCESS_KEY_SECRET=
ALIYUN_SMS_SIGN_NAME=
ALIYUN_SMS_TEMPLATE_CODE=
ALIYUN_SMS_REGION=cn-hangzhou
ALIYUN_PNVS_SCHEME_NAME=
```

### ASR
Tencent mode:
```env
ASR_MODE=tencent
TENCENT_SECRET_ID=
TENCENT_SECRET_KEY=
TENCENT_ASR_APP_ID=
```

### LLM proxy
Bailian / DashScope mode:
```env
LLM_MODE=bailian
DASHSCOPE_API_KEY=
LLM_MODEL=qwen-plus-character
```

The app should keep:
```env
LLM_MODE=proxy
```

Meaning:
- Backend talks to DashScope
- App talks only to your backend
- Users do not need to configure provider API keys

## Security notes
- Never commit `.env`
- Never paste full API keys, tokens, SMS codes, or full phone numbers into logs or chat
- If a secret may have leaked, rotate it immediately

## Current verification baseline
- `flutter analyze`
- `flutter test`
- `go test ./...`
- Manual checks:
  - SMS send / verify
  - restart does not lose login state in MySQL mode
  - voice ASR can write text into chat
  - chat can call backend proxy AI
