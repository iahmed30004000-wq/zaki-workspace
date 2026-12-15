import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../net/api_result.dart';
import '../providers.dart' show workspaceApiProvider;

/// The places of the site's own map the person is offered (`GET /api/me/places` → `{ places: [{ key, href }] }`): the keys, or null when the answer is
/// not there (an older server, the line down) — then the bar draws every place, so a failure never takes one away. Read again when the person changes.
final offeredPlacesProvider = FutureProvider<Set<String>?>((ref) async {
  ref.watch(sessionProvider.select((s) => s.me?.id));
  final r = await ref.watch(workspaceApiProvider).getJson('/api/me/places');
  if (r is Ok<Map<String, dynamic>>) {
    final list = r.value['places'];
    if (list is List) return <String>{for (final p in list) if (p is Map && p['key'] is String) p['key'] as String};
  }
  return null;
});
