String scopedStorageKey({
  required String baseKey,
  required String? userId,
}) {
  final u = (userId ?? '').trim();
  if (u.isEmpty) return baseKey;
  return 'u_${u}_$baseKey';
}

