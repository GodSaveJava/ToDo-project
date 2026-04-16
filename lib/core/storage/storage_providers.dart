import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'local_storage.dart';

/// LocalStorage 单例 provider（由 `main.dart` 通过 overrideWithValue 注入）
final localStorageProvider = Provider<LocalStorage>((ref) {
  throw UnimplementedError(
    'localStorageProvider must be overridden in ProviderScope',
  );
});

