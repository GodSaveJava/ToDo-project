import '../../core/storage/local_storage.dart';
import '../../core/storage/scoped_keys.dart';
import 'models/settings.dart';

/// 设置持久化仓库
///
/// - 存储 key：`app_settings`
/// - 读取失败时静默回退到默认值，不崩溃
class SettingsRepository {
  SettingsRepository(this._storage, {required this.userId});

  final LocalStorage _storage;
  final String? userId;

  static const _kKey = 'app_settings';

  /// 读取设置，找不到或解析失败时返回默认值
  AppSettings loadSettings() {
    final map = _storage.readMap(_key(_kKey));
    if (map == null) return const AppSettings();
    try {
      return AppSettings.fromJson(map);
    } catch (_) {
      return const AppSettings();
    }
  }

  /// 保存当前设置
  Future<void> saveSettings(AppSettings settings) async {
    await _storage.writeMap(_key(_kKey), settings.toJson());
  }

  /// 重置为默认设置
  Future<void> resetSettings() async {
    await _storage.remove(_key(_kKey));
  }

  String _key(String baseKey) => scopedStorageKey(baseKey: baseKey, userId: userId);
}
