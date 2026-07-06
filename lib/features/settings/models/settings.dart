class AppSettings {
  const AppSettings({
    this.animationIntensity = 1.0,
    this.voiceLocale = 'auto',
    this.enableTts = false,
    this.reminderEnabled = false,
    this.tone = AiTone.warm,
    this.coachingIntensity = CoachingIntensity.balanced,
    this.nudgeFrequency = 2,
  });

  final double animationIntensity;
  final String voiceLocale;
  final bool enableTts;
  final bool reminderEnabled;
  final AiTone tone;
  final CoachingIntensity coachingIntensity;
  final int nudgeFrequency;

  AppSettings copyWith({
    double? animationIntensity,
    String? voiceLocale,
    bool? enableTts,
    bool? reminderEnabled,
    AiTone? tone,
    CoachingIntensity? coachingIntensity,
    int? nudgeFrequency,
  }) {
    return AppSettings(
      animationIntensity: animationIntensity ?? this.animationIntensity,
      voiceLocale: voiceLocale ?? this.voiceLocale,
      enableTts: enableTts ?? this.enableTts,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      tone: tone ?? this.tone,
      coachingIntensity: coachingIntensity ?? this.coachingIntensity,
      nudgeFrequency: nudgeFrequency ?? this.nudgeFrequency,
    );
  }

  Map<String, dynamic> toJson() => {
        'animationIntensity': animationIntensity,
        'voiceLocale': voiceLocale,
        'enableTts': enableTts,
        'reminderEnabled': reminderEnabled,
        'tone': tone.name,
        'coachingIntensity': coachingIntensity.name,
        'nudgeFrequency': nudgeFrequency,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      animationIntensity:
          (json['animationIntensity'] as num?)?.toDouble() ?? 1.0,
      voiceLocale: json['voiceLocale'] as String? ?? 'auto',
      enableTts: json['enableTts'] as bool? ?? false,
      reminderEnabled: json['reminderEnabled'] as bool? ?? false,
      tone: json['tone'] != null
          ? AiTone.values.byName(json['tone'] as String)
          : AiTone.warm,
      coachingIntensity: json['coachingIntensity'] != null
          ? CoachingIntensity.values.byName(json['coachingIntensity'] as String)
          : CoachingIntensity.balanced,
      nudgeFrequency: ((json['nudgeFrequency'] as num?)?.toInt() ?? 2).clamp(
        1,
        5,
      ),
    );
  }
}

enum AiTone { warm, humorous, calm }

enum CoachingIntensity { gentle, balanced, focused }
