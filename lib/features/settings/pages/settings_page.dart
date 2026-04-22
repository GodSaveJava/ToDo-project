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
      backgroundColor: AppTokens.bg0,
      appBar: AppBar(
        backgroundColor: AppTokens.bg1,
        title: const Text('设置', style: TextStyle(color: Colors.white, fontSize: 18)),
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const _SectionTitle('账号'),
          _Card(
            child: ListTile(
              title: Text(
                auth.isAuthenticated ? '已登录' : '未登录',
                style: const TextStyle(color: Colors.white),
              ),
              subtitle: Text(
                auth.session?.phone != null && auth.session!.phone!.trim().isNotEmpty
                    ? _maskPhone(auth.session!.phone!)
                    : '手机号已隐藏',
                style: TextStyle(
                  color: Colors.white.withAlpha(128),
                  fontSize: 12,
                ),
              ),
              trailing: TextButton(
                onPressed: auth.isAuthenticated
                    ? () async {
                        final ok = await _confirmSignOut(context);
                        if (!ok) return;
                        await ref.read(authControllerProvider).signOut();
                      }
                    : null,
                child: Text(
                  auth.isSigningOut ? '退出中…' : '退出登录',
                  style: const TextStyle(color: AppTokens.accentPink),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const _SectionTitle('AI 语气'),
          _Card(
            child: RadioGroup<AiTone>(
              groupValue: settings.tone,
              onChanged: (v) {
                if (v != null) {
                  ref.read(settingsControllerProvider).setTone(v);
                }
              },
              child: Column(
                children: AiTone.values.map((tone) {
                  final labels = {
                    AiTone.warm: '温暖陪伴',
                    AiTone.humorous: '幽默逗趣',
                    AiTone.calm: '平静理性',
                  };
                  return RadioListTile<AiTone>(
                    value: tone,
                    title: Text(
                      labels[tone] ?? tone.name,
                      style: const TextStyle(color: Colors.white),
                    ),
                    activeColor: AppTokens.accentBlue,
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const _SectionTitle('语音'),
          _Card(
            child: Column(
              children: [
                ListTile(
                  title: const Text('识别语言', style: TextStyle(color: Colors.white)),
                  subtitle: Text(
                    _localeLabel(settings.voiceLocale),
                    style: TextStyle(
                      color: Colors.white.withAlpha(128),
                      fontSize: 12,
                    ),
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
                    child: const Icon(Icons.language, color: Colors.white54),
                  ),
                ),
                const Divider(height: 1, color: Colors.white12),
                SwitchListTile(
                  value: settings.enableTts,
                  title: const Text('启用 AI 语音朗读', style: TextStyle(color: Colors.white)),
                  subtitle: Text(
                    '开发中：后续接入 TTS',
                    style: TextStyle(
                      color: Colors.white.withAlpha(128),
                      fontSize: 12,
                    ),
                  ),
                  activeThumbColor: AppTokens.accentBlue,
                  onChanged: (v) => ref.read(settingsControllerProvider).setEnableTts(v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const _SectionTitle('动效强度'),
          _Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  const Text('低', style: TextStyle(color: Colors.white54)),
                  Expanded(
                    child: Slider(
                      value: settings.animationIntensity,
                      min: 0,
                      max: 1,
                      divisions: 4,
                      activeColor: AppTokens.accentIndigo,
                      onChanged: (v) =>
                          ref.read(settingsControllerProvider).setAnimationIntensity(v),
                    ),
                  ),
                  const Text('高', style: TextStyle(color: Colors.white54)),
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
          color: Colors.white54,
          fontSize: 13,
          fontWeight: FontWeight.w600,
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
        color: AppTokens.bg1,
        borderRadius: BorderRadius.circular(AppTokens.rCard),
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
        '退出后需要重新获取验证码才能登录。',
        style: TextStyle(color: Colors.white70),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('取消', style: TextStyle(color: Colors.white70)),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('退出登录', style: TextStyle(color: AppTokens.accentPink)),
        ),
      ],
    ),
  );
  return res ?? false;
}

