import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../chat/chat_state.dart' show reportIfSignedOut;
import '../chat/json.dart';
import '../net/api_result.dart';
import '../projects/projects_state.dart' show Loaded;
import '../providers.dart';

/// One person's line of «الأداء والتطوير» for the current period (`GET /api/team-development/people`): score, band and light as the site computed them.
class ScoreRow {
  ScoreRow(this.json);
  final Map<String, dynamic> json;

  String get userId => strOr(json, 'userId');
  String get name => strOr(json, 'name');
  String? get jobTitle => strOf(json, 'jobTitle');
  num? get score => json['score'] is num ? json['score'] as num : null;
  String? get band => strOf(json, 'band');
  String? get light => strOf(json, 'light');
  String? get suggestedLight => strOf(json, 'suggestedLight');
}

/// ⚠️ People's scores are read live and never kept on the phone. Only the owner and supervisors are answered; anybody else gets 404 and `closed`.
class ScoreTableController extends Notifier<Loaded<List<ScoreRow>>> {
  @override
  Loaded<List<ScoreRow>> build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    return const Loaded<List<ScoreRow>>();
  }

  Future<void> refresh() async {
    final r = await ref.read(workspaceApiProvider).getJson('/api/team-development/people');
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        final table = mapOf(value, 'table') ?? const <String, dynamic>{};
        state = state.copyWith(data: listOfMaps(table, 'rows').map(ScoreRow.new).toList(growable: false), loaded: true, clearFailure: true, closed: false);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 403 || failure.status == 404);
    }
  }
}

final scoreTableProvider = NotifierProvider<ScoreTableController, Loaded<List<ScoreRow>>>(ScoreTableController.new);
