import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../chat/chat_state.dart' show reportIfSignedOut;
import '../chat/json.dart';
import '../net/api_result.dart';
import '../projects/projects_state.dart' show Loaded;
import '../providers.dart';

/// One «نتفرّج سوا» session of `GET /api/watch/home`.
class WatchSession {
  WatchSession(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get title => strOr(json, 'title');
  bool get live => boolOf(json, 'live');
  int get people => intOr(json, 'peopleCount');
  String get hostName => strOr(mapOf(json, 'host') ?? const <String, dynamic>{}, 'name');
  String get conversationId => strOr(json, 'conversationId');
  DateTime? get createdAt => DateTime.tryParse(strOr(json, 'createdAt'));
}

/// The sessions the person may see in their current space. The video player and its shared remote stay on the site (they need a player the phone does not have yet); the phone reaches the session's talk, which is an ordinary chat.
class WatchController extends Notifier<Loaded<List<WatchSession>>> {
  @override
  Loaded<List<WatchSession>> build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    return const Loaded<List<WatchSession>>();
  }

  Future<void> refresh() async {
    final r = await ref.read(workspaceApiProvider).getJson('/api/watch/home');
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: listOfMaps(value, 'sessions').map(WatchSession.new).toList(growable: false), loaded: true, clearFailure: true, closed: false);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 403 || failure.status == 404);
    }
  }
}

final watchProvider = NotifierProvider<WatchController, Loaded<List<WatchSession>>>(WatchController.new);
