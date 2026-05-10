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
        title: const Text('设置'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
        children: [
          _Card(
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: AppTokens.bg2,
                child: Icon(Icons.person_outline, color: AppTokens.accentMint),
              ),
              title: Text(
                auth.isAuthenticated ? '已登录' : '未登录',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                auth.session?.phone != null && auth.session!.phone!.trim().isNotEmpty
                    ? _maskPhone(auth.session!.phone!)
                    : '手机号已隐藏',
                style: const TextStyle(color: Colors.white60, fontSize: 12),
              ),
              trailing: FilledButton.tonal(
                onPressed: auth.isAuthenticated
                    ? () async {
                        final ok = await _confirmSignOut(context);
                        if (!ok) return;
                        await ref.read(authControllerProvider).signOut();
                      }
                    : null,
                style: FilledButton.styleFrom(
                  foregroundColor: AppTokens.accentPink,
                  backgroundColor: AppTokens.accentPink.withValues(alpha: 0.14),
                ),
                child: Text(auth.isSigningOut ? '退出中' : '退出'),
              ),
            ),
          ),
          const SizedBox(height: 12),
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
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    tileColor: selected ? AppTokens.accentBlue.withValues(alpha: 0.14) : null,
                    leading: Icon(
                      selected ? Icons.radio_button_checked : Icons.radio_button_off,
                      color: selected ? AppTokens.accentBlue : Colors.white54,
                    ),
                    title: Text(
                      labels[tone] ?? tone.name,
                      style: const TextStyle(color: Colors.white),
                    ),
                    onTap: () => ref.read(settingsControllerProvider).setTone(tone),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const _SectionTitle('督促强度'),
          _Card(
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Column(
                children: CoachingIntensity.values.map((level) {
                  final labels = {
                    CoachingIntensity.gentle: '轻柔',
                    CoachingIntensity.balanced: '平衡',
                    CoachingIntensity.focused: '紧凑',
                  };
                  final selected = settings.coachingIntensity == level;
                  return ListTile(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    tileColor: selected ? AppTokens.accentBlue.withValues(alpha: 0.14) : null,
                    leading: Icon(
                      selected ? Icons.radio_button_checked : Icons.radio_button_off,
                      color: selected ? AppTokens.accentBlue : Colors.white54,
                    ),
                    title: Text(
                      labels[level] ?? level.name,
                      style: const TextStyle(color: Colors.white),
                    ),
                    onTap: () => ref.read(settingsControllerProvider).setCoachingIntensity(level),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const _SectionTitle('语音与提醒'),
          _Card(
            child: Column(
              children: [
                ListTile(
                  title: const Text('识别语言', style: TextStyle(color: Colors.white)),
                  subtitle: Text(
                    _localeLabel(settings.voiceLocale),
                    style: const TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                  trailing: PopupMenuButton<String>(
                    color: AppTokens.bg1,
                    onSelected: (v) => ref.read(settingsControllerProvider).setVoiceLocale(v),
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: 'auto',
                        child: Text('自动', style: TextStyle(color: Colors.white)),
                      ),
                      PopupMenuItem(
                        value: 'zh_CN',
                        child: Text('中文（简体）', style: TextStyle(color: Colors.white)),
                      ),
                      PopupMenuItem(
                        value: 'en_US',
                        child: Text('English (US)', style: TextStyle(color: Colors.white)),
                      ),
                    ],
                    child: const Icon(Icons.language, color: Colors.white70),
                  ),
                ),
                const Divider(height: 1, color: Colors.white12),
                SwitchListTile(
                  value: settings.enableTts,
                  title: const Text('启用 AI 语音朗读', style: TextStyle(color: Colors.white)),
                  subtitle: const Text(
                    '开发中：当前为占位开关',
                    style: TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                  activeThumbColor: AppTokens.accentBlue,
                  onChanged: (v) => ref.read(settingsControllerProvider).setEnableTts(v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const _SectionTitle('动效强度'),
          _Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '当前：${(settings.animationIntensity * 100).round()}%',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  Slider(
                    value: settings.animationIntensity,
                    min: 0,
                    max: 1,
                    divisions: 4,
                    activeColor: AppTokens.accentIndigo,
                    onChanged: (v) =>
                        ref.read(settingsControllerProvider).setAnimationIntensity(v),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const _SectionTitle('Nudge Frequency'),
          _Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Every ${settings.nudgeFrequency} avoidant signals trigger 1 nudge',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  Slider(
                    value: settings.nudgeFrequency.toDouble(),
                    min: 1,
                    max: 5,
                    divisions: 4,
                    activeColor: AppTokens.accentIndigo,
                    onChanged: (v) =>
                        ref.read(settingsControllerProvider).setNudgeFrequency(v.round()),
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
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          color: AppTokens.ink,
          fontSize: 13,
          fontWeight: FontWeight.w700,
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
        color: AppTokens.bg1.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(AppTokens.rCard),
        border: Border.all(color: AppTokens.accentBlue.withValues(alpha: 0.2), width: 1),
      ),
      child: child,
    );
  }
}

String _localeLabel(String value) {
  final v = value.trim();
  return switch (v) {
    '' || 'auto' => '自动',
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
      backgroundColor: AppTokens.bg1,
      title: const Text('退出登录？', style: TextStyle(color: Colors.white)),
      content: const Text(
        '退出后需要重新获取验证码登录。',
        style: TextStyle(color: Colors.white70),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('取消'),
        ),
        FilledButton.tonal(
          style: FilledButton.styleFrom(
            foregroundColor: AppTokens.accentPink,
          ),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('退出登录'),
        ),
      ],
    ),
  );
  return res ?? false;
}
