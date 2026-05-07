import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_tokens.dart';
import '../../tasks/task_providers.dart';
import '../../tasks/models/task.dart';
import '../chat_providers.dart';
import '../models/message.dart';

class ChatPage extends ConsumerStatefulWidget {
  const ChatPage({super.key});

  @override
  ConsumerState<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends ConsumerState<ChatPage> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _send() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    final chat = ref.read(chatControllerProvider);
    chat.addUserMessage(text);
    _controller.clear();
    chat.requestAiReply();
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(chatControllerProvider);
    final messages = chat.messages;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            const _TopBar(),
            const SizedBox(height: 10),
            const _HeroCard(),
            const SizedBox(height: 10),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                children: [
                  if (messages.isEmpty)
                    const _AiBubble(
                      text: '好的，我们一步步来。先从一件最小的事开始。',
                      time: '--:--',
                    )
                  else
                    ...messages.map((message) {
                      if (message.role == ChatRole.user) {
                        return _UserBubble(
                          text: message.text,
                          time: _hm(message.createdAt),
                        );
                      }
                      return _AiBubble(
                        text: message.text,
                        time: _hm(message.createdAt),
                      );
                    }),
                  if (chat.taskSuggestions.isNotEmpty)
                    _TaskConfirmCard(tasks: chat.taskSuggestions),
                ],
              ),
            ),
            if (chat.isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: LinearProgressIndicator(
                  minHeight: 3,
                  borderRadius: BorderRadius.all(Radius.circular(999)),
                  color: AppTokens.accentBlue,
                ),
              ),
            if (chat.errorMessage.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  chat.errorMessage,
                  style: const TextStyle(color: Colors.redAccent),
                ),
              ),
            _Composer(controller: _controller, onSend: _send),
          ],
        ),
      ),
    );
  }

  static String _hm(DateTime t) {
    final hh = t.hour.toString().padLeft(2, '0');
    final mm = t.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          const _CircleIcon(icon: Icons.menu),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              children: [
                Text('ChatFlow', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
                SizedBox(height: 4),
                Text('专注 · 减压 · 成就', style: TextStyle(color: AppTokens.inkMuted)),
              ],
            ),
          ),
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.72),
              shape: BoxShape.circle,
              border: AppTokens.appBorder(0.34),
              boxShadow: const [AppTokens.softShadow],
            ),
            child: const Icon(Icons.person, color: AppTokens.inkMuted),
          ),
        ],
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              gradient: AppTokens.glassGradient,
              borderRadius: BorderRadius.circular(24),
              border: AppTokens.glassBorder(0.18),
              boxShadow: const [
                AppTokens.glassShadow,
                AppTokens.glassInnerGlow,
              ],
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.favorite, color: AppTokens.accentBlue, size: 16),
                          SizedBox(width: 6),
                          Text('今日提醒', style: TextStyle(color: AppTokens.accentBlue, fontSize: 13, fontWeight: FontWeight.w600)),
                        ],
                      ),
                      SizedBox(height: 6),
                      Text(
                        '先做一件最小的事',
                        style: TextStyle(fontSize: 22, height: 1.2, fontWeight: FontWeight.w700),
                      ),
                      SizedBox(height: 4),
                      Text('小步骤，大改变。', style: TextStyle(fontSize: 14, color: AppTokens.inkMuted)),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        AppTokens.accentBlue.withValues(alpha: 0.15),
                        AppTokens.accentPink.withValues(alpha: 0.12),
                      ],
                    ),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.2), width: 1),
                  ),
                  child: const Icon(Icons.local_florist_outlined, color: AppTokens.accentBlue, size: 28),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UserBubble extends StatelessWidget {
  const _UserBubble({required this.text, required this.time});

  final String text;
  final String time;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: ClipRRect(
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(4),
          bottomLeft: Radius.circular(20),
          bottomRight: Radius.circular(20),
        ),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            margin: const EdgeInsets.only(top: 16, left: 90),
            padding: const EdgeInsets.fromLTRB(20, 16, 18, 14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppTokens.accentBlue.withValues(alpha: 0.15),
                  AppTokens.accentPink.withValues(alpha: 0.12),
                ],
              ),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(4),
                bottomLeft: Radius.circular(20),
                bottomRight: Radius.circular(20),
              ),
              border: Border.all(
                color: AppTokens.accentBlue.withValues(alpha: 0.25),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppTokens.accentBlue.withValues(alpha: 0.12),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(text, style: const TextStyle(fontSize: 16, height: 1.5)),
                const SizedBox(height: 8),
                Text(time, style: const TextStyle(color: AppTokens.inkMuted, fontSize: 12)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AiBubble extends StatelessWidget {
  const _AiBubble({required this.text, required this.time});

  final String text;
  final String time;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        const Padding(
          padding: EdgeInsets.only(right: 12),
          child: _CircleIcon(icon: Icons.smart_toy, size: 18),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(4),
              topRight: Radius.circular(20),
              bottomLeft: Radius.circular(20),
              bottomRight: Radius.circular(20),
            ),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                margin: const EdgeInsets.only(top: 16, right: 44),
                padding: const EdgeInsets.fromLTRB(20, 16, 18, 14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white.withValues(alpha: 0.12),
                      Colors.white.withValues(alpha: 0.08),
                    ],
                  ),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(4),
                    topRight: Radius.circular(20),
                    bottomLeft: Radius.circular(20),
                    bottomRight: Radius.circular(20),
                  ),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.18), width: 1.5),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x08000000),
                      blurRadius: 12,
                      offset: Offset(0, 2),
                    ),
                    BoxShadow(
                      color: Color(0x04000000),
                      blurRadius: 24,
                      offset: Offset(0, 8),
                    ),
                    BoxShadow(
                      color: Color(0x1AFFFFFF),
                      blurRadius: 0,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(text, style: const TextStyle(fontSize: 16, height: 1.6, color: AppTokens.ink)),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(time, style: const TextStyle(color: AppTokens.inkMuted, fontSize: 12)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TaskConfirmCard extends ConsumerWidget {
  const _TaskConfirmCard({required this.tasks});

  final List<TaskSuggestion> tasks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cleaned = tasks.where((it) => it.title.trim().isNotEmpty).take(6).toList();
    return ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          margin: const EdgeInsets.only(top: 14),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: AppTokens.glassGradient,
            borderRadius: BorderRadius.circular(30),
            border: AppTokens.glassBorder(0.18),
            boxShadow: const [
              AppTokens.glassShadow,
              AppTokens.glassInnerGlow,
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('要把这些步骤加入你的任务清单吗？', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 10),
              ...cleaned.map(
                (task) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.12), width: 1),
                  ),
                  child: Row(
                    children: [
                      _TaskKindBadge(kind: task.kind),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(task.title, style: const TextStyle(fontSize: 15)),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _ActionButton(
                      text: '稍后再说',
                      primary: false,
                      onTap: () => ref.read(chatControllerProvider).clearTaskSuggestions(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _ActionButton(
                      text: '加入任务',
                      primary: true,
                      onTap: () {
                        final taskCtrl = ref.read(taskControllerProvider);
                        for (final task in cleaned) {
                          taskCtrl.addTask(
                            task.title,
                            kind: task.kind,
                          );
                        }
                        ref.read(chatControllerProvider).clearTaskSuggestions();
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TaskKindBadge extends StatelessWidget {
  const _TaskKindBadge({required this.kind});

  final TaskKind kind;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (kind) {
      TaskKind.mainline => ('主线', const Color(0xFF5B6EAE)),
      TaskKind.bait => ('诱饵', const Color(0xFF8F63BF)),
      TaskKind.recovery => ('恢复', const Color(0xFF3D9B7A)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.text,
    required this.primary,
    required this.onTap,
  });

  final String text;
  final bool primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Ink(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(
          gradient: primary ? AppTokens.primaryGradient : null,
          color: primary ? null : Colors.white.withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(999),
          boxShadow: const [AppTokens.softShadow],
        ),
        child: Center(
          child: Text(
            text,
            style: TextStyle(
              color: primary ? Colors.white : AppTokens.ink,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({required this.controller, required this.onSend});

  final TextEditingController controller;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
            decoration: BoxDecoration(
              gradient: AppTokens.glassGradient,
              borderRadius: BorderRadius.circular(28),
              border: AppTokens.glassBorder(0.18),
              boxShadow: const [
                AppTokens.glassShadow,
                AppTokens.glassInnerGlow,
              ],
            ),
            child: Row(
              children: [
                const _CircleIcon(icon: Icons.add, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: controller,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => onSend(),
                    decoration: const InputDecoration(hintText: '输入消息...'),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: onSend,
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          AppTokens.accentBlue.withValues(alpha: 0.9),
                          AppTokens.accentPink.withValues(alpha: 0.8),
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppTokens.accentBlue.withValues(alpha: 0.3),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Icon(Icons.mic, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CircleIcon extends StatelessWidget {
  const _CircleIcon({required this.icon, this.size = 22});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: 0.7),
        border: AppTokens.appBorder(0.35),
        boxShadow: const [AppTokens.softShadow],
      ),
      child: Icon(icon, color: AppTokens.ink, size: size),
    );
  }
}
