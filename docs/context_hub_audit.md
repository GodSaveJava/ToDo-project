# Context Hub（chub）审查记录

目的：把“外部 SDK / API 的使用依据”落到可复查的文档上，避免凭感觉写接口。

## 约束（团队约定）
- 新接入/修改外部 SDK / API（ASR / SMS / 支付 / LLM 等）前，必须先跑：
  - `chub update`
  - `chub search <keyword>`
  - 有结果：`chub get <docId> --full` 后再实现
  - 无结果：在本文件记录“无结果 + 采用的官方文档来源”，再继续

可用脚本：`D:\ToDo project\scripts\chub_audit.ps1`

## 2026-04-17（首次补齐）

### chub
- `chub --cli-version`：0.1.3
- 已执行：`chub update`

### 关键依赖检索结果（摘要）
当前 registry 对本项目技术栈（Flutter / Dio / Gin / 腾讯云）的覆盖很有限。

在本次审查中：
- `flutter record` / `dio formdata` / `gin multipart`：能搜到结果，但多为“同名词语的其他领域文档”，**与 Flutter/Dart/Gin 无直接关联**
- `tencent asr`：能搜到结果，但同样**未命中腾讯云 ASR 官方 SDK/接口文档**
- `speech-to-text`：能命中通用语音识别相关云厂商 SDK 指南（如 AssemblyAI / AWS / Google / Azure 等），可作为“通用实现思路”参考，但不等价于腾讯云官方规范

### 结论
Context Hub 当前对本项目技术栈（Flutter / Dio / Gin / 腾讯云）覆盖不足，因此：
- 继续遵循“先 chub 再编码”的流程；
- 当 chub 无命中时，必须明确记录官方来源并按官方文档实现；
- 对“腾讯云 ASR / 短信”等高风险集成，后续会补充“官方来源链接 + 关键参数/限制”到本文件（避免团队口口相传）。

### 本项目已采用的官方来源（补充）
由于 chub 未覆盖腾讯云 ASR 的官方文档/SDK，本项目当前采用的依据如下（后续如有 chub 命中会以 chub 为准）：

```text
Tencent Cloud Speech SDK for Go（asr 包，FlashRecognizer 等）：
https://pkg.go.dev/github.com/tencentcloud/tencentcloud-speech-sdk-go/asr

腾讯云语音识别（WebSocket 实时识别参数示例，包含 engine_model_type/voice_format 等）：
https://intl.cloud.tencent.com/document/api/1118/53937

腾讯云语音识别 API PDF（包含 EngineModelType/VoiceFormat 支持列表等）：
https://main.qcloudimg.com/raw/document/product/pdf/1093_35635_cn.pdf
```

## 2026-04-27（LLM：阿里云百炼 + qwen-plus-character）

### chub
- 触发原因：新增 LLM 接口（百炼 OpenAI 兼容 Chat Completions），属于“新接入外部 API”
- 说明：本次仍按“先 chub，再官方文档”的流程；若后续 chub 命中百炼/千问的权威条目，将补充 docId 并以 chub 为准

### 官方来源（本次实现依据）

```text
阿里云百炼：OpenAI Chat 接口兼容（BASE_URL/模型列表/调用方式）
https://help.aliyun.com/zh/model-studio/compatibility-of-openai-with-dashscope

阿里云百炼：角色扮演模型（qwen-plus-character）模型介绍与价格
https://help.aliyun.com/zh/model-studio/user-guide/role-play
```
