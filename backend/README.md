# 后端（Go + Gin）— 短信登录 MVP

提供短信验证码登录 + refresh token，会配合 Flutter 客户端的 `AUTH_BASE_URL` 使用。

## 不安装 Docker（内存模式，推荐先联调）
1) 安装 Go（建议 1.22+），并确保 `go version` 可用
2) 复制环境变量：
   - `cp .env.example .env`
   - 保持 `STORAGE_MODE=memory`（默认就是）
3) 启动服务：
   - `go run ./cmd/server`

默认 `SMS_MODE=mock`：不会发真实短信，会把验证码打印到日志（便于联调）。

> 注意：当 `STORAGE_MODE=memory` 时，后端重启会清空内存数据（包括 refresh token）。
> 如果你在 App 里遇到 401（鉴权失败），通常需要重新登录获取新的 access token。

## 语音识别（ASR）
后端提供 `POST /v1/asr/transcribe`：
- 入参：`multipart/form-data`，字段：
  - `file`：音频文件
  - `engineType`：可选，默认 `16k_zh`
  - `format`：可选，默认从文件后缀推断（如 `wav`）
- 鉴权：需要 `Authorization: Bearer <accessToken>`（复用短信登录拿到的 access token）

模式：
- `ASR_MODE=mock`（默认）：不调用腾讯云，直接返回固定转写，便于前端先跑通闭环
- `ASR_MODE=tencent`：调用腾讯云语音识别（FlashRecognition），需要配置：
  - `TENCENT_SECRET_ID` / `TENCENT_SECRET_KEY`
  - `TENCENT_ASR_APP_ID`（腾讯云账号 AppID）

## 本地启动（推荐 Docker）
1) 复制环境变量：
   - `cp .env.example .env`
2) 启动 MySQL + Redis：
   - `docker compose up -d`
3) 初始化数据库（首次）：
   - `docker exec -i chatflow-mysql mysql -uroot -pchatflow chatflow < ./migrations/001_init.sql`
4) 启动服务：
   - `go run ./cmd/server`

默认监听：`http://127.0.0.1:8080`

## 短信模式
默认 `SMS_MODE=mock`：不会发真实短信，会把验证码打印到日志（便于联调）。

要发真实短信（腾讯云短信）：
- 设置 `SMS_MODE=tencent`
- 配置 `.env` 中的腾讯云参数（见 `.env.example`）
