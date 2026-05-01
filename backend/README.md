# 后端（Go + Gin）短信登录 MVP

提供短信验证码登录 + refresh token，并与 Flutter 客户端的 `AUTH_BASE_URL` 配合使用。

## 不安装 Docker（内存模式，推荐先联调）
1) 安装 Go（建议 1.22+），确保 `go version` 可用  
2) 配置环境变量（推荐在仓库根目录放 `.env`）：
   - 参考 `D:\ToDo project\backend\.env.example` 或 `D:\ToDo project\.env.example`
   - 保持 `STORAGE_MODE=memory`
3) 启动：
   - `cd backend`
   - `go run ./cmd/server`

> 注意：当 `STORAGE_MODE=memory` 时，后端重启会清空内存数据（包含 refresh token）。  
> 如果 App 遇到 401（鉴权失败），通常需要重新登录获取新 token。

## 使用 MySQL + Redis（更接近生产）
1) 安装并启动 Docker Desktop  
2) 启动依赖（在 `D:\ToDo project\backend` 目录）：
   - `docker compose up -d`
   - 或者一键脚本：`powershell -ExecutionPolicy Bypass -File .\\scripts\\dev-up.ps1`
3) 初始化建表（PowerShell）：
   - `Get-Content .\migrations\001_init.sql -Raw | docker exec -i chatflow-mysql mysql -uroot -pchatflow chatflow`
   - 或者：`powershell -ExecutionPolicy Bypass -File .\\scripts\\migrate.ps1`
4) 配置 `.env`：
   - `STORAGE_MODE=mysql`
   - `MYSQL_DSN=...`
   - `REDIS_ADDR=...`
5) 启动后端：`go run ./cmd/server`

常见排查：
- `docker ps` 确认 `chatflow-mysql` / `chatflow-redis` 正在运行
- `go run ./cmd/server` 启动时如果报 `redis connect failed`，通常是 Docker Desktop 未启动或端口被占用
- Windows 开了系统代理时，`curl http://127.0.0.1:8080/healthz` 可能会走代理；建议设置 `NO_PROXY=localhost,127.0.0.1`

## 语音识别（ASR）
后端提供：
- `POST /v1/asr/transcribe`
- `GET /v1/asr/stream`

模式：
- `ASR_MODE=mock`：不调用云端，返回固定转写（便于前端先跑通闭环）
- `ASR_MODE=tencent`：调用腾讯云语音识别（FlashRecognition），需要配置：
  - `TENCENT_SECRET_ID / TENCENT_SECRET_KEY`
  - `TENCENT_ASR_APP_ID`

## 短信模式（SMS）
模式：
- `SMS_MODE=mock`：不发真实短信（可选 `SMS_MOCK_ECHO_CODE=1` 输出验证码到日志，仅限本机开发）
- `SMS_MODE=aliyun`：阿里云 PNVS 短信验证服务（SendSmsVerifyCode / CheckSmsVerifyCode）

要发真实短信（阿里云 PNVS）：
- 设置 `SMS_MODE=aliyun`
- 配置：
  - `ALIYUN_ACCESS_KEY_ID / ALIYUN_ACCESS_KEY_SECRET`
  - `ALIYUN_SMS_SIGN_NAME / ALIYUN_SMS_TEMPLATE_CODE`（可选：`ALIYUN_SMS_REGION`）

安全提示：
- 不要把密钥、验证码、token、完整手机号提交到 git 或粘贴到聊天里（必要时只保留 last4）
- 如果你怀疑密钥已泄露，请尽快在控制台轮换/禁用旧密钥

## New data APIs (auth required)

All endpoints below require header:
- `Authorization: Bearer <accessToken>`

### Tasks
- `GET /v1/tasks` -> list current user's tasks
- `POST /v1/tasks` body: `{ "title": "..." }`
- `PATCH /v1/tasks/:id` body: `{ "title"?: "...", "isDone"?: true|false }`
- `DELETE /v1/tasks/:id`

### Chat Messages
- `GET /v1/chat/messages?limit=200`
- `POST /v1/chat/messages` body: `{ "role": "user|assistant|system", "text": "...", "createdAt"?: RFC3339 }`
- `DELETE /v1/chat/messages` -> clear current user's chat history
