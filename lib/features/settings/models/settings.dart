class AppSettings {
  const AppSettings({
    this.animationIntensity = 1.0,
    this.voiceLocale = 'zh_CN',
    this.enableTts = false,
    this.reminderEnabled = false,
    this.tone = AiTone.warm,
  });

  /// 0.0 ~ 1.0：动效强度（减少过载）
  final double animationIntensity;

  /// 语音识别语言（可选）
  final String voiceLocale;

  /// 是否启用 TTS（陪伴感，可选）
  final bool enableTts;

  /// 温柔提醒开关（必须可关闭）
  final bool reminderEnabled;

  /// AI 语气偏好
  final AiTone tone;

  AppSettings copyWith({
    double? animationIntensity,
    String? voiceLocale,
    bool? enableTts,
    bool? reminderEnabled,
    AiTone? tone,
  }) {
    return AppSettings(
      animationIntensity: animationIntensity ?? this.animationIntensity,
      voiceLocale: voiceLocale ?? this.voiceLocale,
      enableTts: enableTts ?? this.enableTts,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      tone: tone ?? this.tone,
    );
  }

  Map<String, dynamic> toJson() => {
        'animationIntensity': animationIntensity,
        'voiceLocale': voiceLocale,
        'enableTts': enableTts,
        'reminderEnabled': reminderEnabled,
        'tone': tone.name,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      animationIntensity: (json['animationIntensity'] as num?)?.toDouble() ?? 1.0,
      voiceLocale: json['voiceLocale'] as String? ?? 'zh_CN',
      enableTts: json['enableTts'] as bool? ?? false,
      reminderEnabled: json['reminderEnabled'] as bool? ?? false,
      tone: json['tone'] != null
          ? AiTone.values.byName(json['tone'] as String)
          : AiTone.warm,
    );
  }
}

enum AiTone { warm, humorous, calm }
