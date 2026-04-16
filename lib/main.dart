import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'core/env/env_config.dart';
import 'core/storage/local_storage.dart';
import 'core/storage/storage_providers.dart';
import 'features/auth/auth_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await EnvConfig.load();
  final storage = await LocalStorage.init();

  final container = ProviderContainer(
    overrides: [
      localStorageProvider.overrideWithValue(storage),
    ],
  );

  // 先初始化鉴权（决定是否进入主功能模块）
  await container.read(authControllerProvider).init();

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const ChatFlowApp(),
    ),
  );
}
