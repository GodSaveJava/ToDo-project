import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/auth_providers.dart';
import '../features/auth/pages/auth_page.dart';
import '../features/chat/pages/chat_page.dart';
import '../features/rewards/widgets/reward_overlay.dart';
import '../features/settings/pages/settings_page.dart';
import '../features/tasks/pages/tasks_page.dart';
import '../features/voice/voice_screen.dart';
import 'theme/app_tokens.dart';

class ChatFlowApp extends StatelessWidget {
  const ChatFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(999),
      borderSide: BorderSide.none,
    );

    return MaterialApp(
      title: 'ChatFlow',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: AppTokens.bg0,
        colorScheme: const ColorScheme.light(
          primary: AppTokens.accentBlue,
          secondary: AppTokens.accentPink,
          surface: Colors.white,
        ),
        textTheme: const TextTheme(
          headlineSmall: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 36,
            height: 1.2,
            color: AppTokens.ink,
          ),
          titleLarge: TextStyle(
            fontWeight: FontWeight.w700,
            color: AppTokens.ink,
          ),
          titleMedium: TextStyle(
            fontWeight: FontWeight.w600,
            color: AppTokens.ink,
          ),
          bodyMedium: TextStyle(
            fontSize: 16,
            height: 1.45,
            color: AppTokens.ink,
          ),
          bodySmall: TextStyle(
            fontSize: 13,
            color: AppTokens.inkMuted,
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          isDense: true,
          filled: true,
          fillColor: Colors.white.withValues(alpha: 0.72),
          contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          hintStyle: TextStyle(color: AppTokens.inkMuted.withValues(alpha: 0.75)),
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
          indicatorColor: AppTokens.accentIndigo.withValues(alpha: 0.45),
          indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? AppTokens.accentBlue : AppTokens.inkMuted,
            );
          }),
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
        body: Center(child: CircularProgressIndicator(color: AppTokens.accentBlue)),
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
            IndexedStack(index: _index, children: _pages),
            const RewardOverlay(),
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(32),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: AppTokens.cardGradient,
                    borderRadius: BorderRadius.circular(32),
                    border: AppTokens.appBorder(0.32),
                    boxShadow: const [AppTokens.cardShadow],
                  ),
                  child: NavigationBar(
                    height: 80,
                    selectedIndex: _index,
                    onDestinationSelected: (index) => setState(() => _index = index),
                    labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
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
    );
  }
}
