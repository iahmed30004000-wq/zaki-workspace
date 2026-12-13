import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../chat/chat_state.dart' show reportIfSignedOut;
import '../chat/json.dart';
import '../net/api_result.dart';
import '../projects/projects_state.dart' show Loaded;
import '../providers.dart';

const List<String> requestTabs = <String>['waiting', 'mine'];

/// One line of the inbox (`GET /api/work/requests`): what waits, who asked, where it is, and the phone's own screen for it when there is one.
class RequestRow {
  RequestRow(this.json);
  final Map<String, dynamic> json;

  String get kind => strOr(json, 'kind');
  String get id => strOr(json, 'id');
  String get title => strOr(json, 'title');
  String? get place => strOf(json, 'place');
  DateTime? get at => DateTime.tryParse(strOr(json, 'at'));
  String? get byName => strOf(json, 'byName') ?? strOf(json, 'fromName');
  String? get waitingOn => strOf(json, 'waitingOn');
  bool get canAct => boolOf(json, 'canDecide') || boolOf(json, 'canAnswer') || boolOf(json, 'canTake') || boolOf(json, 'canResolve');

  /// The screen the phone has for this row; null for the ones it has not (a card for review).
  String? get route => switch (kind) {
        'approval' => '/approval/$id',
        'assign' => '/task/${strOr(json, 'taskId')}',
        'ticket' => '/ticket/$id',
        'sheet' => '/product/$id',
        _ => null,
      };
}

class RequestSection {
  RequestSection(this.json);
  final Map<String, dynamic> json;

  String get key => strOr(json, 'key');
  int get total => intOr(json, 'total');
  List<RequestRow> get rows => listOfMaps(json, 'rows').map(RequestRow.new).toList(growable: false);
}

class RequestsAnswer {
  RequestsAnswer(this.json);
  final Map<String, dynamic> json;

  int get total => intOr(json, 'total');
  List<RequestSection> get sections => listOfMaps(json, 'sections').map(RequestSection.new).toList(growable: false);
}

/// «الطلبات»: what waits for the person («بانتظاري») and what they asked («طلباتي»). Read only: every action is done on the row's own screen, which asks the site again.
class RequestsController extends Notifier<Loaded<RequestsAnswer>> {
  String _tab = 'waiting';
  String get tab => _tab;

  @override
  Loaded<RequestsAnswer> build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    _tab = 'waiting';
    return const Loaded<RequestsAnswer>();
  }

  Future<void> open({String? tab}) async {
    if (tab != null && tab != _tab) {
      _tab = tab;
      state = const Loaded<RequestsAnswer>();
    }
    final asked = _tab;
    final r = await ref.read(workspaceApiProvider).getJson('/api/work/requests', query: <String, String>{'tab': asked});
    if (!ref.mounted || asked != _tab) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: RequestsAnswer(value), loaded: true, clearFailure: true, closed: false);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 403 || failure.status == 404);
    }
  }
}

final requestsProvider = NotifierProvider<RequestsController, Loaded<RequestsAnswer>>(RequestsController.new);
