import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_tokens.dart';
import '../models/settings.dart';
import '../settings_providers.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.watch(settingsControllerProvider);
    final settings = ctrl.settings;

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
          _SectionTitle('AI 语气'),
          _Card(
            child: Column(
              children: AiTone.values.map((tone) {
                final labels = {AiTone.warm: '温暖陪伴', AiTone.humorous: '幽默逗趣', AiTone.calm: '平静理性'};
                return RadioListTile<AiTone>(
                  value: tone,
                  groupValue: settings.tone,
                  title: Text(labels[tone] ?? tone.name, style: const TextStyle(color: Colors.white)),
                  activeColor: AppTokens.accentBlue,
                  onChanged: (v) {
                    if (v != null) ref.read(settingsControllerProvider).setTone(v);
                  },
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),
          _SectionTitle('语音'),
          _Card(
            child: SwitchListTile(
              value: settings.enableTts,
              title: const Text('启用 AI 语音朗读', style: TextStyle(color: Colors.white)),
              subtitle: Text('让 AI 用语音回复你', style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 12)),
              activeColor: AppTokens.accentBlue,
              onChanged: (v) => ref.read(settingsControllerProvider).setEnableTts(v),
            ),
          ),
          const SizedBox(height: 16),
          _SectionTitle('动效强度'),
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
                      onChanged: (v) => ref.read(settingsControllerProvider).setAnimationIntensity(v),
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
      child: Text(title, style: const TextStyle(color: Colors.white54, fontSize: 13, fontWeight: FontWeight.w600)),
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
