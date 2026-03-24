import 'package:flutter/material.dart';

import '../app/theme/app_tokens.dart';
import '../features/chat/pages/chat_page.dart';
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
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: AppTokens.bg0,
        colorScheme: const ColorScheme.dark(
          primary: AppTokens.accentBlue,
          secondary: AppTokens.accentPink,
        ),
      ),
      home: const _MainShell(),
    );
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
