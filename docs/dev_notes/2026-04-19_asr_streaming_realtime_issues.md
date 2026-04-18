# 2026-04-19：流式 WS 实时识别（真机）问题记录

## 现象

1) **按住说话无法持续录音**

- 表现：手指按下后，很快就像“松开”一样结束；无法稳定保持录音状态。
- 设备日志常见伴随：`abandonAudioFocusRequest`、厂商 AudioRecord 日志（华为/HarmonyOS 常见）。

2) **上方提示中文乱码**

- 表现：UI 提示文案出现乱码（疑似历史文件编码问题，非本次 WS 功能本身）。

## 当前状态

- 代码可编译、`flutter analyze` 通过。
- 已实现后端 `/v1/asr/stream`（WebSocket）与 Flutter 端流式发送（见 `docs/asr_stream_ws.md`）。

## 推测原因（待验证）

- 录音“自动结束”可能是 Pointer/手势被系统打断（厂商“长按拖拽增强”/触摸取消/焦点切换导致 `onPointerCancel` 或 `onPointerUp` 被触发）。
- 文案乱码可能来自部分 Dart 文件非 UTF-8 编码或历史拷贝时被错误转码。

## 明天优先排查清单

1) 手势层：将 `Listener(onPointerDown/Up/Cancel)` 替换为更稳定的长按手势（如 `GestureDetector.onLongPressStart/End`），并打印 `pointerCancel` 触发来源。
2) 音频层：确认 `record` 插件在该机型的编码/采样率是否支持稳定持续录音；必要时切换录音配置或开启/关闭回声消除等参数（若插件支持）。
3) 编码层：统一相关 UI 文案文件为 UTF-8（优先 `lib/features/voice/*`、`lib/features/auth/*`），并加一个仓库级校验脚本防止混入异常编码。

