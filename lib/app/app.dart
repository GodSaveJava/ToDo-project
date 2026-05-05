import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/theme/app_tokens.dart';
import '../features/auth/auth_providers.dart';
import '../features/auth/pages/auth_page.dart';
import '../features/chat/pages/chat_page.dart';
import '../features/rewards/widgets/reward_overlay.dart';
import '../features/settings/pages/settings_page.dart';
import '../features/tasks/pages/tasks_page.dart';
import '../features/voice/voice_screen.dart';

class ChatFlowApp extends StatelessWidget {
  const ChatFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ToDo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppTokens.bg0,
        colorScheme: const ColorScheme.dark(
          primary: AppTokens.accentBlue,
          secondary: AppTokens.accentMint,
          surface: AppTokens.bg1,
        ),
        textTheme: const TextTheme(
          headlineSmall: TextStyle(fontWeight: FontWeight.w700, letterSpacing: -0.2),
          titleMedium: TextStyle(fontWeight: FontWeight.w600),
          bodyMedium: TextStyle(height: 1.35),
        ),
        appBarTheme: const AppBarTheme(
          elevation: 0,
          centerTitle: false,
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppTokens.bg2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      home: const _AuthGate(),
    );
  }
}

class _AuthGate extends ConsumerWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
    return Container(
      decoration: const BoxDecoration(gradient: AppTokens.backgroundGradient),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            IndexedStack(
              index: _index,
              children: _pages,
            ),
            const RewardOverlay(),
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppTokens.rLarge),
              child: NavigationBar(
                height: 70,
                labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                backgroundColor: AppTokens.bgCard,
                indicatorColor: AppTokens.accentBlue.withValues(alpha: 0.22),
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
                    selectedIcon: Icon(Icons.mic, color: AppTokens.accentMint),
                    label: '语音',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.checklist_outlined),
                    selectedIcon: Icon(Icons.checklist, color: AppTokens.accentIndigo),
                    label: '任务',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.settings_outlined),
                    selectedIcon: Icon(Icons.settings, color: AppTokens.accentPink),
                    label: '设置',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
