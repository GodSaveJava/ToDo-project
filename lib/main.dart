import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'core/env/env_config.dart';
import 'core/storage/local_storage.dart';
import 'features/chat/chat_providers.dart';
import 'features/settings/settings_providers.dart';
import 'features/tasks/task_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await EnvConfig.load();
  final storage = await LocalStorage.init();

  final container = ProviderContainer(
    overrides: [
      localStorageProvider.overrideWithValue(storage),
    ],
  );

  await Future.wait([
    container.read(taskControllerProvider).init(),
    container.read(settingsControllerProvider).init(),
    container.read(chatControllerProvider).init(),
  ]);

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const ChatFlowApp(),
    ),
  );
}
