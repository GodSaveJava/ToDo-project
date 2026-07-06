import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_tokens.dart';
import '../../auth/auth_providers.dart';
import '../models/settings.dart';
import '../settings_providers.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.watch(settingsControllerProvider);
    final settings = ctrl.settings;
    final auth = ref.watch(authControllerProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          '设置',
          style: TextStyle(
            fontFamily: 'Noto Serif SC',
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppTokens.ink,
            letterSpacing: 2.0,
          ),
        ),
        iconTheme: const IconThemeData(color: AppTokens.ink),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 30),
        children: [
          _Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 8,
              ),
              leading: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppTokens.bg0,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTokens.ink, width: 0.8),
                ),
                child: const Icon(Icons.person_outline, color: AppTokens.ink),
              ),
              title: Text(
                auth.isAuthenticated ? '已登录' : '未登录',
                style: const TextStyle(
                  color: AppTokens.ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
              subtitle: Text(
                auth.session?.phone != null &&
                        auth.session!.phone!.trim().isNotEmpty
                    ? _maskPhone(auth.session!.phone!)
                    : '账号已安全保护',
                style: const TextStyle(color: AppTokens.inkMuted, fontSize: 12),
              ),
              trailing: auth.isAuthenticated
                  ? OutlinedButton(
                      onPressed: () async {
                        final ok = await _confirmSignOut(context);
                        if (!ok) return;
                        await ref.read(authControllerProvider).signOut();
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTokens.ink,
                        side: const BorderSide(
                          color: AppTokens.ink,
                          width: 1.0,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                      ),
                      child: Text(auth.isSigningOut ? '退出中' : '退出登录'),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 16),
          const _SectionTitle('AI 语气'),
          _Card(
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Column(
                children: AiTone.values.map((tone) {
                  final labels = {
                    AiTone.warm: '温暖陪伴',
                    AiTone.humorous: '轻松幽默',
                    AiTone.calm: '平静理性',
                  };
                  final selected = settings.tone == tone;
                  return ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    tileColor: selected ? AppTokens.bg0 : null,
                    leading: Icon(
                      selected
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      color: selected ? AppTokens.ink : AppTokens.inkMuted,
                      size: 20,
                    ),
                    title: Text(
                      labels[tone] ?? tone.name,
                      style: const TextStyle(
                        fontFamily: 'Noto Serif SC',
                        color: AppTokens.ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    onTap: () =>
                        ref.read(settingsControllerProvider).setTone(tone),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const _SectionTitle('督促强度'),
          _Card(
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Column(
                children: CoachingIntensity.values.map((level) {
                  final labels = {
                    CoachingIntensity.gentle: '轻柔 · 润物无声',
                    CoachingIntensity.balanced: '平衡 · 节奏适宜',
                    CoachingIntensity.focused: '紧凑 · 效率监督',
                  };
                  final selected = settings.coachingIntensity == level;
                  return ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    tileColor: selected ? AppTokens.bg0 : null,
                    leading: Icon(
                      selected
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      color: selected ? AppTokens.ink : AppTokens.inkMuted,
                      size: 20,
                    ),
                    title: Text(
                      labels[level] ?? level.name,
                      style: const TextStyle(
                        fontFamily: 'Noto Serif SC',
                        color: AppTokens.ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    onTap: () => ref
                        .read(settingsControllerProvider)
                        .setCoachingIntensity(level),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const _SectionTitle('语音与提醒'),
          _Card(
            child: Column(
              children: [
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  title: const Text(
                    '识别语言',
                    style: TextStyle(
                      fontFamily: 'Noto Serif SC',
                      color: AppTokens.ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: Text(
                    _localeLabel(settings.voiceLocale),
                    style: const TextStyle(
                      color: AppTokens.inkMuted,
                      fontSize: 12,
                    ),
                  ),
                  trailing: PopupMenuButton<String>(
                    color: AppTokens.bg2,
                    surfaceTintColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: const BorderSide(color: AppTokens.ink, width: 1.0),
                    ),
                    onSelected: (v) =>
                        ref.read(settingsControllerProvider).setVoiceLocale(v),
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: 'auto',
                        child: Text(
                          '自动',
                          style: TextStyle(
                            color: AppTokens.ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'zh_CN',
                        child: Text(
                          '中文（简体）',
                          style: TextStyle(
                            color: AppTokens.ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'en_US',
                        child: Text(
                          'English (US)',
                          style: TextStyle(
                            color: AppTokens.ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppTokens.bg0,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppTokens.ink, width: 0.8),
                      ),
                      child: const Icon(
                        Icons.language,
                        color: AppTokens.ink,
                        size: 18,
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1, color: AppTokens.bg0),
                SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  value: settings.enableTts,
                  title: const Text(
                    '启用 AI 语音朗读',
                    style: TextStyle(
                      fontFamily: 'Noto Serif SC',
                      color: AppTokens.ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: const Text(
                    '开发中：启用后回复将以柔和声音播报',
                    style: TextStyle(color: AppTokens.inkMuted, fontSize: 12),
                  ),
                  activeThumbColor: AppTokens.ink,
                  activeTrackColor: AppTokens.bg0,
                  inactiveThumbColor: Colors.white,
                  inactiveTrackColor: AppTokens.bg1,
                  onChanged: (v) =>
                      ref.read(settingsControllerProvider).setEnableTts(v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const _SectionTitle('动效强度'),
          _Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '当前动效：${(settings.animationIntensity * 100).round()}%',
                    style: const TextStyle(
                      color: AppTokens.ink,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Slider(
                    value: settings.animationIntensity,
                    min: 0,
                    max: 1,
                    divisions: 4,
                    activeColor: AppTokens.ink,
                    inactiveColor: AppTokens.bg0,
                    onChanged: (v) => ref
                        .read(settingsControllerProvider)
                        .setAnimationIntensity(v),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const _SectionTitle('反规避与防分心 (Nudge Frequency)'),
          _Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '每检测到 ${settings.nudgeFrequency} 次规避/逃避行为，AI 触发一次微督促',
                    style: const TextStyle(
                      color: AppTokens.ink,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Slider(
                    value: settings.nudgeFrequency.toDouble(),
                    min: 1,
                    max: 5,
                    divisions: 4,
                    activeColor: AppTokens.ink,
                    inactiveColor: AppTokens.bg0,
                    onChanged: (v) => ref
                        .read(settingsControllerProvider)
                        .setNudgeFrequency(v.round()),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontFamily: 'Noto Serif SC',
          color: AppTokens.inkMuted,
          fontSize: 13,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.0,
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTokens.bg2,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTokens.ink, width: 1.0),
      ),
      child: child,
    );
  }
}

String _localeLabel(String value) {
  final v = value.trim();
  return switch (v) {
    '' || 'auto' => '自动识别（系统语言）',
    'zh_CN' => '中文（简体）',
    'en_US' => 'English (US)',
    _ => v,
  };
}

String _maskPhone(String phone) {
  final p = phone.trim();
  if (p.length < 7) return p;
  return '${p.substring(0, 3)}****${p.substring(p.length - 4)}';
}

Future<bool> _confirmSignOut(BuildContext context) async {
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppTokens.bg2,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppTokens.ink, width: 1.0),
      ),
      title: const Text(
        '退出登录？',
        style: TextStyle(
          fontFamily: 'Noto Serif SC',
          fontWeight: FontWeight.w700,
          color: AppTokens.ink,
        ),
      ),
      content: const Text(
        '退出后需要重新获取验证码登录，当前本地未同步的草稿可能会丢失。',
        style: TextStyle(color: AppTokens.inkMuted, height: 1.4),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text(
            '取消',
            style: TextStyle(
              color: AppTokens.inkMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTokens.ink,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
              side: const BorderSide(color: AppTokens.ink),
            ),
          ),
          child: const Text(
            '退出登录',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
  return res ?? false;
}
