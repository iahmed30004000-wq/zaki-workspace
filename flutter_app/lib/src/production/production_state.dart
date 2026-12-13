import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../chat/chat_state.dart' show reportIfSignedOut;
import '../chat/json.dart';
import '../net/api_result.dart';
import '../projects/projects_state.dart' show Loaded, WriteOutcome;
import '../providers.dart';

/// One line of the day's checklist (`GET /api/production`): a recurring job, who it is for, and when it was ticked.
class RoutineItem {
  RoutineItem(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get title => strOr(json, 'title');
  String? get description => strOf(json, 'description');
  String? get departmentName => strOf(json, 'departmentName');
  String? get assigneeName => strOf(json, 'assigneeName');
  DateTime? get doneAt => DateTime.tryParse(strOr(json, 'doneAt'));
  bool get done => doneAt != null;

  /// A routine that became a recurring task: its old log is shown, never ticked again.
  bool get archived => boolOf(json, 'archived');
}

class Checklist {
  Checklist(this.json);
  final Map<String, dynamic> json;

  /// The company's day, `YYYY-MM-DD`, exactly as the site names it.
  String get day => strOr(json, 'day');
  List<RoutineItem> get items => listOfMaps(json, 'items').map(RoutineItem.new).toList(growable: false);
  int get doneCount => items.where((i) => i.done).length;
}

/// `2026-12-13` ± n days, by the calendar alone (the site names the day in the company's zone, so no clock of the phone is involved).
String shiftDay(String day, int by) {
  final p = day.split('-');
  if (p.length != 3) return day;
  final d = DateTime.utc(int.tryParse(p[0]) ?? 1970, int.tryParse(p[1]) ?? 1, int.tryParse(p[2]) ?? 1).add(Duration(days: by));
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year.toString().padLeft(4, '0')}-${two(d.month)}-${two(d.day)}';
}

/// The daily checklist. Without a day the site answers with the company's today.
class ProductionController extends Notifier<Loaded<Checklist>> {
  String? _day;

  @override
  Loaded<Checklist> build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    _day = null;
    return const Loaded<Checklist>();
  }

  Future<void> open({String? day}) async {
    _day = day ?? _day;
    final r = await ref.read(workspaceApiProvider).getJson('/api/production', query: <String, String>{'day': ?_day});
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        final c = Checklist(value);
        _day = c.day.isEmpty ? _day : c.day;
        state = state.copyWith(data: c, loaded: true, clearFailure: true, closed: false);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 403 || failure.status == 404);
    }
  }

  Future<void> shift(int by) async {
    final d = state.data?.day;
    if (d == null || d.isEmpty) return;
    await open(day: shiftDay(d, by));
  }

  Future<void> refresh() => open();

  Future<WriteOutcome> tick(RoutineItem item, bool done) async {
    final day = state.data?.day;
    if (day == null) return const WriteOutcome();
    final r = await ref.read(workspaceApiProvider).sendJson('POST', '/api/production/checklist', body: <String, Object?>{'routineId': item.id, 'day': day, 'done': done});
    if (!ref.mounted) return const WriteOutcome();
    switch (r) {
      case Ok():
        await open();
        return const WriteOutcome();
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        return WriteOutcome(failure);
    }
  }
}

final productionProvider = NotifierProvider<ProductionController, Loaded<Checklist>>(ProductionController.new);
