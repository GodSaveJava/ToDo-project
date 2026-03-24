import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// 底层持久化封装（SharedPreferences）
///
/// 职责：统一读写 JSON 字符串列表 / 单个 JSON 对象，
/// 让上层 Repository 只关心业务模型的序列化，不关心存储 key 管理。
class LocalStorage {
  LocalStorage._(this._prefs);

  final SharedPreferences _prefs;

  /// 必须在 App 启动时调用一次（main.dart 中 await）
  static Future<LocalStorage> init() async {
    final prefs = await SharedPreferences.getInstance();
    return LocalStorage._(prefs);
  }

  // ─── List<Map> ────────────────────────────────────────────

  /// 读取一个 JSON 对象列表（找不到 key 返回空列表）
  List<Map<String, dynamic>> readList(String key) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<Map<String, dynamic>>().toList();
      }
    } catch (_) {}
    return const [];
  }

  /// 写入一个 JSON 对象列表
  Future<void> writeList(String key, List<Map<String, dynamic>> items) async {
    await _prefs.setString(key, jsonEncode(items));
  }

  // ─── 单个 Map ──────────────────────────────────────────────

  /// 读取单个 JSON 对象（找不到 key 返回 null）
  Map<String, dynamic>? readMap(String key) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return null;
  }

  /// 写入单个 JSON 对象
  Future<void> writeMap(String key, Map<String, dynamic> value) async {
    await _prefs.setString(key, jsonEncode(value));
  }

  // ─── 工具 ─────────────────────────────────────────────────

  /// 删除某个 key（用于重置/清空）
  Future<void> remove(String key) async {
    await _prefs.remove(key);
  }

  /// 清空所有数据（慎用）
  Future<void> clearAll() async {
    await _prefs.clear();
  }
}
