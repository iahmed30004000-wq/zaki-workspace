import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../chat/chat_state.dart' show reportIfSignedOut;
import '../chat/json.dart';
import '../net/api_result.dart';
import '../projects/projects_state.dart' show Loaded;
import '../providers.dart';

/// One card of «كل المساحات» (`GET /api/spaces/overview`): numbers only, never the work inside.
class SpaceCard {
  SpaceCard(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get name => strOr(json, 'name');
  String get emoji => strOr(json, 'emoji');
  String get kind => strOr(json, 'kind');
  int get members => intOr(json, 'members');
  int get open => intOr(json, 'open');
  int get overdue => intOr(json, 'overdue');
  int get unread => intOr(json, 'unread');
}

class SpacesAnswer {
  SpacesAnswer(this.json);
  final Map<String, dynamic> json;

  List<SpaceCard> get cards => listOfMaps(json, 'cards').map(SpaceCard.new).toList(growable: false);
  String? get hereId => strOf(json, 'hereId');
  List<Map<String, dynamic>> get archived => listOfMaps(json, 'archived');
}

/// «كل المساحات»: the owner's and the admins' look over every space. Anybody else is refused by the site (404), and `closed` then says so.
class SpacesController extends Notifier<Loaded<SpacesAnswer>> {
  @override
  Loaded<SpacesAnswer> build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    return const Loaded<SpacesAnswer>();
  }

  Future<void> refresh() async {
    final r = await ref.read(workspaceApiProvider).getJson('/api/spaces/overview');
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: SpacesAnswer(value), loaded: true, clearFailure: true, closed: false);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 403 || failure.status == 404);
    }
  }
}

final spacesProvider = NotifierProvider<SpacesController, Loaded<SpacesAnswer>>(SpacesController.new);
