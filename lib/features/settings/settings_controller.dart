import 'package:flutter/foundation.dart';

import 'coaching_profile_api.dart';
import 'models/settings.dart';
import 'settings_repository.dart';

/// 设置控制器
/// - 启动时从持久化加载设置
/// - 每次变更后自动保存
class SettingsController extends ChangeNotifier {
  SettingsController({
    required SettingsRepository repository,
    CoachingProfileApi? coachingProfileApi,
  })  : _repo = repository,
        _coachingProfileApi = coachingProfileApi;

  final SettingsRepository _repo;
  final CoachingProfileApi? _coachingProfileApi;

  AppSettings _settings = const AppSettings();
  bool _isInitialized = false;

  AppSettings get settings => _settings;
  bool get isInitialized => _isInitialized;

  /// 启动时调用：从本地加载设置
  Future<void> init() async {
    if (_isInitialized) return;
    _settings = _repo.loadSettings();
    final cloud = await _coachingProfileApi?.loadProfile(_settings);
    if (cloud != null) {
      _settings = cloud;
      await _repo.saveSettings(_settings);
    }
    _isInitialized = true;
    notifyListeners();
  }

  void setAnimationIntensity(double value) {
    final v = value.clamp(0.0, 1.0);
    _settings = _settings.copyWith(animationIntensity: v);
    notifyListeners();
    _persist();
  }

  void setTone(AiTone tone) {
    _settings = _settings.copyWith(tone: tone);
    notifyListeners();
    _persist();
    _syncProfileBestEffort();
  }

  void setCoachingIntensity(CoachingIntensity intensity) {
    _settings = _settings.copyWith(coachingIntensity: intensity);
    notifyListeners();
    _persist();
    _syncProfileBestEffort();
  }

  void setNudgeFrequency(int value) {
    final clamped = value.clamp(1, 5);
    _settings = _settings.copyWith(nudgeFrequency: clamped);
    notifyListeners();
    _persist();
    _syncProfileBestEffort();
  }

  void setEnableTts(bool enable) {
    _settings = _settings.copyWith(enableTts: enable);
    notifyListeners();
    _persist();
  }

  void setReminderEnabled(bool enable) {
    _settings = _settings.copyWith(reminderEnabled: enable);
    notifyListeners();
    _persist();
  }

  void setVoiceLocale(String locale) {
    _settings = _settings.copyWith(voiceLocale: locale);
    notifyListeners();
    _persist();
  }

  /// 重置为默认设置
  Future<void> resetToDefaults() async {
    _settings = const AppSettings();
    await _repo.resetSettings();
    notifyListeners();
  }

  // ─── 私有 ────────────────────────────────────────────────

  void _persist() {
    _repo.saveSettings(_settings);
  }

  void _syncProfileBestEffort() {
    Future.microtask(() async {
      await _coachingProfileApi?.saveProfile(_settings);
    });
  }
}
