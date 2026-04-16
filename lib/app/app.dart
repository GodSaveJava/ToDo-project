import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/theme/app_tokens.dart';
import '../features/auth/auth_providers.dart';
import '../features/auth/pages/auth_page.dart';
import '../features/chat/pages/chat_page.dart';
import '../features/chat/chat_providers.dart';
import '../features/settings/pages/settings_page.dart';
import '../features/settings/settings_providers.dart';
import '../features/tasks/pages/tasks_page.dart';
import '../features/tasks/task_providers.dart';
import '../features/voice/voice_screen.dart';

class ChatFlowApp extends StatelessWidget {
  const ChatFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ToDo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: AppTokens.bg0,
        colorScheme: const ColorScheme.dark(
          primary: AppTokens.accentBlue,
          secondary: AppTokens.accentPink,
        ),
      ),
      home: const _AuthGate(),
    );
  }
}

class _AuthGate extends ConsumerStatefulWidget {
  const _AuthGate();

  @override
  ConsumerState<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends ConsumerState<_AuthGate> {
  bool _bootstrapped = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _maybeBootstrap();
  }

  void _maybeBootstrap() {
    final auth = ref.read(authControllerProvider);
    if (!auth.isInitialized || !auth.isAuthenticated) return;
    if (_bootstrapped) return;

    _bootstrapped = true;
    Future.microtask(() async {
      await Future.wait([
        ref.read(settingsControllerProvider).init(),
        ref.read(taskControllerProvider).init(),
        ref.read(chatControllerProvider).init(),
      ]);
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);

    if (!auth.isInitialized) {
      return const Scaffold(
        backgroundColor: AppTokens.bg0,
        body: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              color: AppTokens.accentBlue,
              strokeWidth: 2,
            ),
          ),
        ),
      );
    }

    if (!auth.isAuthenticated) {
      return const AuthPage();
    }

    _maybeBootstrap();
    return const _MainShell();
  }
}

class _MainShell extends StatefulWidget {
  const _MainShell();

  @override
  State<_MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<_MainShell> {
  int _index = 0;

  static const _pages = [
    ChatPage(),
    VoiceScreen(),
    TasksPage(),
    SettingsPage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: _pages,
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: AppTokens.bg1,
        indicatorColor: AppTokens.accentIndigo.withOpacity(0.3),
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline),
            selectedIcon: Icon(Icons.chat_bubble, color: AppTokens.accentBlue),
            label: '聊天',
          ),
          NavigationDestination(
            icon: Icon(Icons.mic_none),
            selectedIcon: Icon(Icons.mic, color: AppTokens.accentPink),
            label: '语音',
          ),
          NavigationDestination(
            icon: Icon(Icons.checklist_outlined),
            selectedIcon: Icon(Icons.checklist, color: AppTokens.accentIndigo),
            label: '任务',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings, color: Colors.white70),
            label: '设置',
          ),
        ],
      ),
    );
  }
}
