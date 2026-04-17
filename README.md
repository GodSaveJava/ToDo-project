# ChatFlow / ToDo（ADHD 友好语音聊天）

一个“语音第一”的 ADHD 友好聊天式 ToDo：用温柔的对话把大任务拆小、给即时鼓励，并把可执行的下一步自动变成任务清单。

## MVP（当前目标）
- 真短信登录（腾讯云短信 + Go/Gin 后端）
- 文本/语音产生聊天消息
- 假 AI 温柔回复 + 给出 1–3 条“下一步”建议（用于任务提取）
- 任务完成触发全局庆祝与夸夸
- 本地持久化，并按用户隔离（不同手机号不串数据）

## 编程规范（Context Hub）
推荐安装并使用 Context Hub（`chub`）来获取最新、权威的技术文档与规范：
1) `npm install -g @aisuite/chub`
2) `chub search flutter`
3) `chub get flutter --full`

> 说明：此工具主要给 coding agent 使用，用于减少“凭空写 API”的错误。

## 运行 App（Flutter）
1) 配置 `D:\\ToDo project\\.env`（示例字段见下方）
2) `flutter pub get`
3) `flutter run`

### .env 示例
```
# Auth 后端地址
AUTH_BASE_URL=http://127.0.0.1:8080

# 语音识别模式：cloud（推荐，走后端云端 ASR）/ system（走手机系统语音识别）
ASR_MODE=cloud

# LLM 目前默认用 fake（不需要 key）
LLM_MODE=fake

# 未来接入时可用（暂不需要）
LLM_API_KEY=...
LLM_BASE_URL=...
LLM_USE_PROXY=false
```

> Android 模拟器访问宿主机后端通常用 `http://10.0.2.2:8080`。
>
> **推荐（真机/模拟器通用）**：使用端口反向代理
> - `adb reverse tcp:8080 tcp:8080`
> - App 访问 `http://127.0.0.1:8080`

## 运行后端（Go + Gin）
后端在 `D:\\ToDo project\\backend`。

推荐本地启动 MySQL + Redis（需要 Docker）：
1) `cd backend`
2) `docker compose up -d`
3) `go run ./cmd/server`

环境变量（示例）在 `backend\\.env.example`。

## 权限说明
- 麦克风：语音识别（按住说话）
- 网络：登录、短信验证码、后续 AI 服务
