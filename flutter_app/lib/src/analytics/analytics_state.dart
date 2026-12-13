import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../chat/chat_state.dart' show reportIfSignedOut;
import '../chat/json.dart';
import '../net/api_result.dart';
import '../projects/projects_state.dart' show Loaded;
import '../providers.dart';

/// «التقارير» (`GET /api/analytics`): the numbers the site's report draws, as the site counted them for what this person may see.
class Analytics {
  Analytics(this.json);
  final Map<String, dynamic> json;

  int get total => intOr(json, 'total');
  int get open => intOr(json, 'open');
  int get completed => intOr(json, 'completed');
  int get overdue => intOr(json, 'overdue');
  int get created30 => intOr(json, 'created30');
  int get completed30 => intOr(json, 'completed30');
  int get upcoming7 => intOr(json, 'upcoming7');
  int get ideas => intOr(json, 'ideas');
  int get workspaces => intOr(json, 'workspaces');
  int get projects => intOr(json, 'projects');

  /// The share of finished tasks, rounded like the site; null while there are no tasks.
  int? get completionRate => total > 0 ? (completed / total * 100).round() : null;

  Map<String, int> get byPriority => <String, int>{for (final r in listOfMaps(json, 'byPriority')) strOr(r, 'priority'): intOr(r, 'n')};
  Map<String, int> get ideasByStatus => <String, int>{for (final r in listOfMaps(json, 'ideasByStatus')) strOr(r, 'status'): intOr(r, 'n')};
  List<({String name, int n})> get workload => <({String name, int n})>[for (final r in listOfMaps(json, 'workload')) (name: strOr(r, 'name'), n: intOr(r, 'n'))];
}

/// ⚠️ The company's numbers and its staff's workload are read live and never kept on the phone; an external partner and a person without the reports box are refused by the site.
class AnalyticsController extends Notifier<Loaded<Analytics>> {
  @override
  Loaded<Analytics> build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    return const Loaded<Analytics>();
  }

  Future<void> refresh() async {
    final r = await ref.read(workspaceApiProvider).getJson('/api/analytics');
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: Analytics(value), loaded: true, clearFailure: true, closed: false);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 403 || failure.status == 404);
    }
  }
}

final analyticsProvider = NotifierProvider<AnalyticsController, Loaded<Analytics>>(AnalyticsController.new);
