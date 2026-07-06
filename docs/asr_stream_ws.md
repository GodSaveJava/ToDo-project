# ASR 流式 WebSocket（App ↔ Backend ↔ 腾讯云）

## 后端入口

- WebSocket：`GET /v1/asr/stream`
- 鉴权：`Authorization: Bearer <accessToken>`

## 客户端 → 后端：消息协议（MVP）

1) 首帧（Text/JSON）

```json
{
  "type": "start",
  "engineType": "16k_zh",
  "format": "pcm",
  "needVad": 1,
  "filterPunc": 0
}
```

2) 音频帧（Binary）

- 16kHz / 16-bit / mono PCM
- 建议按 **40ms 一帧**发送：`1280 bytes`

3) 结束（Text/JSON）

```json
{ "type": "end" }
```

## 后端 → 客户端：消息类型

- `{"type":"ready","voiceId":"..."}`：后端已成功连接腾讯云上游，开始接收音频
- `{"type":"result","text":"...","sliceType":1,"final":0,...}`：识别中结果（可能反复更新）
- `{"type":"final","voiceId":"..."}`：本次流结束（App 端可用最近一次 `result.text` 作为最终文本）
- `{"type":"error","code":400,"message":"..."}`：错误（同时会关闭连接）

## 备注

- 目前（MVP）同一 `userId` 仅允许 1 个并发流，避免资源被占满与计费异常。
- 若服务端 `ASR_MODE != tencent`，会返回 `error`。

