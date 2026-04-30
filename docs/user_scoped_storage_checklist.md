# UserId 本地数据隔离核对清单（Flutter）

目标：同一台设备上，多账号登录时 **Chat / Tasks / Settings** 等本地数据互不串号；旧版本（未隔离）数据在首次登录后可迁移到当前账号。

## 1. 本地存储面（盘点）

### SharedPreferences（业务数据持久化）
- 统一封装：`D:\ToDo project\lib\core\storage\local_storage.dart`
- key 前缀规则：`D:\ToDo project\lib\core\storage\scoped_keys.dart`
- 目前使用场景：
  - Chat：`D:\ToDo project\lib\features\chat\chat_repository.dart`
  - Tasks：`D:\ToDo project\lib\features\tasks\task_repository.dart`
  - Settings：`D:\ToDo project\lib\features\settings\settings_repository.dart`

### Secure Storage（会话令牌）
- 封装：`D:\ToDo project\lib\features\auth\auth_secure_storage.dart`
- 说明：只保存“当前登录态”的 token / session，不需要按 userId 多份隔离；退出登录必须清空。

### 文件缓存（语音录音）
- 代码：`D:\ToDo project\lib\features\voice\cloud_voice_service.dart`
- 说明：录音文件属于短期缓存；不作为“跨账号持久化数据”对待（如需更强隐私，可后续改为 cache 目录并在识别后删除）。

## 2. 需要按 userId 隔离的 key（核对）

SharedPreferences 中，以下业务 key 必须使用 `scopedStorageKey(baseKey, userId)`：
- `chat_messages`（Chat 历史）
- `task_items`（任务列表 + done 列表）
- `app_settings`（设置）

当前实现：三个 Repository 都通过 `_key(baseKey)` 生成最终 key，并依赖 `currentUserIdProvider` 注入 userId。

## 3. 旧数据迁移策略（避免升级后“丢数据”）

触发条件（每个模块一致）：
- 已登录（`userId` 非空）
- 当前账号的 scoped key 为空
- 检测到旧 unscoped key 有数据

迁移行为：
- 读取旧 unscoped key 的 JSON
- 写入到 scoped key
- 删除旧 unscoped key

对应代码：
- Chat：`D:\ToDo project\lib\features\chat\chat_repository.dart`
- Tasks：`D:\ToDo project\lib\features\tasks\task_repository.dart`
- Settings：`D:\ToDo project\lib\features\settings\settings_repository.dart`

## 4. 必要测试（补测）

已覆盖：
- 不同 userId 不串数据（Chat/Tasks/Settings）
- 清理某个 userId 不影响其他 userId
- 旧 unscoped -> scoped 迁移

测试文件：`D:\ToDo project\test\user_scoped_persistence_test.dart`

## 5. 常见风险点（后续检查）

- `userId` 格式异常导致 key 不可控：当前直接拼接到 key 中，后端需保证 userId 简短稳定（建议纯数字或短 UUID）。
- 登录门禁绕过导致写入 unscoped key：应确保未登录无法进入会写入 Chat/Tasks 的路径（或在写入前强制要求 userId）。
- 退出登录策略：退出登录应清空 secure storage 会话；但不应删除已按 userId 隔离的业务数据（除非用户手动“清空数据”）。

