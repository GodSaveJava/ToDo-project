# ChatFlow / ToDo（ADHD 友好语音聊天）

一个“语音第一”的 ADHD 友好聊天 + ToDo：用温柔的对话把大任务拆小、给即时鼓励，并把可执行的下一步自动变成任务清单。

## MVP（当前目标）
- 真短信登录（阿里云 PNVS 短信验证服务 + Go/Gin 后端）
- 文本/语音产生聊天消息
- 假 AI 温柔回复 + 任务建议（用于任务提取）
- 任务完成触发全局奖励
- 本地持久化，并按用户隔离（不同手机号不串数据）

## 编程规范（Context Hub）
推荐安装并使用 Context Hub（`chub`）获取最新、权威的技术文档与规范：
1) `npm install -g @aisuite/chub`
2) `chub search flutter`
3) `chub get flutter --full`

## 运行 App（Flutter）
1) 复制 `D:\ToDo project\.env.example` 为 `D:\ToDo project\.env`（不要提交 `.env`）
2) `flutter pub get`
3) `flutter run`

> 真机/模拟器访问宿主机后端，推荐使用端口反向代理：  
> - `adb reverse tcp:8080 tcp:8080`  
> - App 默认访问 `http://127.0.0.1:8080`

## 运行后端（Go + Gin）
后端目录：`D:\ToDo project\backend`

### 1) 使用内存存储（不需要 Docker）
1) 复制 `D:\ToDo project\.env.example` 为 `D:\ToDo project\.env` 并配置：
   - `JWT_SECRET=...`
   - `SMS_MODE=mock`（本地调试）或 `SMS_MODE=aliyun`（真短信）
2) 启动：
   - `cd backend`
   - `go run .\cmd\server`

### 2) 真短信（阿里云 PNVS 短信验证服务）必要配置
在 `.env` 中设置：
- `SMS_MODE=aliyun`
- `ALIYUN_ACCESS_KEY_ID / ALIYUN_ACCESS_KEY_SECRET`
- `ALIYUN_SMS_SIGN_NAME / ALIYUN_SMS_TEMPLATE_CODE`（可选：`ALIYUN_SMS_REGION`）

安全提示：
- 不要把密钥、验证码、token、完整手机号粘贴到聊天或日志里（必要时只保留 last4）
- 如果你怀疑密钥已泄露，请尽快在控制台轮换/禁用旧密钥

## 权限说明
- 麦克风：语音识别（按住说话）
- 网络：登录、短信验证码、ASR/后续 AI 服务

