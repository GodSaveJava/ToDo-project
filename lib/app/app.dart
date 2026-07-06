import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/auth_providers.dart';
import '../features/auth/pages/auth_page.dart';
import '../features/chat/pages/chat_page.dart';
import '../features/rewards/widgets/reward_overlay.dart';
import '../features/settings/pages/settings_page.dart';
import '../features/tasks/pages/tasks_page.dart';
import '../features/voice/voice_screen.dart';
import 'app_tab_scope.dart';
import 'theme/app_tokens.dart';
import 'widgets/washi_paper_noise.dart';

class ChatFlowApp extends StatelessWidget {
  const ChatFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppTokens.rSmall),
      borderSide: const BorderSide(color: AppTokens.ink, width: 1.0),
    );

    return MaterialApp(
      title: 'ChatFlow',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: AppTokens.bg0,
        colorScheme: const ColorScheme.light(
          primary: AppTokens.ink,
          secondary: AppTokens.accentPink,
          surface: AppTokens.bg2,
        ),
        textTheme: const TextTheme(
          headlineSmall: TextStyle(
            fontFamily: 'Noto Serif SC',
            fontWeight: FontWeight.w700,
            fontSize: 24,
            height: 1.3,
            color: AppTokens.ink,
          ),
          titleLarge: TextStyle(
            fontFamily: 'Noto Serif SC',
            fontWeight: FontWeight.w700,
            color: AppTokens.ink,
          ),
          titleMedium: TextStyle(
            fontFamily: 'Noto Serif SC',
            fontWeight: FontWeight.w600,
            color: AppTokens.ink,
          ),
          bodyMedium: TextStyle(
            fontSize: 15,
            height: 1.6, // Relaxed line height for readability
            letterSpacing: 0.3,
            color: AppTokens.ink,
          ),
          bodySmall: TextStyle(fontSize: 12, color: AppTokens.inkMuted),
        ),
        inputDecorationTheme: InputDecorationTheme(
          isDense: true,
          filled: true,
          fillColor: AppTokens.bg2,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 14,
          ),
          hintStyle: TextStyle(
            color: AppTokens.inkMuted.withValues(alpha: 0.6),
          ),
          border: inputBorder,
          enabledBorder: inputBorder,
          focusedBorder: inputBorder,
          errorBorder: inputBorder,
          focusedErrorBorder: inputBorder,
        ),
        appBarTheme: const AppBarTheme(
          elevation: 0,
          centerTitle: false,
          backgroundColor: Colors.transparent,
          foregroundColor: AppTokens.ink,
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: Colors.transparent,
          elevation: 0,
          indicatorColor: AppTokens.ink.withValues(alpha: 0.08),
          indicatorShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTokens.rSmall),
          ),
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return TextStyle(
              fontSize: 11,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? AppTokens.ink : AppTokens.inkMuted,
            );
          }),
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppTokens.bg2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTokens.rSmall),
            side: const BorderSide(color: AppTokens.ink, width: 0.8),
          ),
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
        body: Center(child: CircularProgressIndicator(color: AppTokens.ink)),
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
    return WashiPaperNoise(
      child: Container(
        decoration: BoxDecoration(
          gradient: AppTokens.temporalBackgroundGradient(),
        ),
        child: AppTabScope(
          selectTab: (index) => setState(() => _index = index),
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: Stack(
              children: [
                IndexedStack(index: _index, children: _pages),
                const RewardOverlay(),
              ],
            ),
            bottomNavigationBar: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppTokens.bg2,
                    borderRadius: BorderRadius.circular(AppTokens.rCard),
                    border: AppTokens.appBorder(0.9),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppTokens.rCard),
                    child: NavigationBar(
                      height: 72,
                      selectedIndex: _index,
                      onDestinationSelected: (index) =>
                          setState(() => _index = index),
                      labelBehavior:
                          NavigationDestinationLabelBehavior.alwaysShow,
                      destinations: const [
                        NavigationDestination(
                          icon: Icon(Icons.forum_outlined),
                          selectedIcon: Icon(Icons.forum),
                          label: '聊天',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.graphic_eq_outlined),
                          selectedIcon: Icon(Icons.graphic_eq),
                          label: '语音',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.check_box_outlined),
                          selectedIcon: Icon(Icons.check_box),
                          label: '任务',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.settings_outlined),
                          selectedIcon: Icon(Icons.settings),
                          label: '设置',
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
