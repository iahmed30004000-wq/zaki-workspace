import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../chat/chat_state.dart' show reportIfSignedOut;
import '../net/api_result.dart';
import '../providers.dart';
import 'calendar_models.dart';

class CalendarState {
  const CalendarState({this.month, this.mine = false, this.data, this.loaded = false, this.failure, this.closed = false});
  final String? month;
  final bool mine;
  final CalendarAnswer? data;
  final bool loaded;
  final ApiFailure? failure;
  final bool closed;

  CalendarState copyWith({String? month, bool? mine, CalendarAnswer? data, bool? loaded, ApiFailure? failure, bool clearFailure = false, bool? closed}) =>
      CalendarState(month: month ?? this.month, mine: mine ?? this.mine, data: data ?? this.data, loaded: loaded ?? this.loaded, failure: clearFailure ? null : (failure ?? this.failure), closed: closed ?? this.closed);
}

/// The month on screen: a month is read from the site and kept; going to another month or turning «مهامي فقط» on reads again (the kept copy of that month shows meanwhile).
class CalendarController extends Notifier<CalendarState> {
  @override
  CalendarState build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    return const CalendarState();
  }

  String _key(String? month, bool mine) => 'calendar:${month ?? 'now'}:${mine ? 'mine' : 'all'}';

  Future<void> open({String? month, bool? mine}) async {
    final m = month ?? state.month;
    final onlyMine = mine ?? state.mine;
    final cached = await ref.read(kvStoreProvider).read(_key(m, onlyMine));
    if (!ref.mounted) return;
    state = CalendarState(month: m, mine: onlyMine, data: cached is Map<String, dynamic> ? CalendarAnswer(cached) : null, loaded: cached is Map<String, dynamic>);
    await refresh();
  }

  Future<void> refresh() async {
    final asked = (state.month, state.mine);
    final r = await ref.read(workspaceApiProvider).getJson('/api/calendar', query: <String, String>{if (asked.$1 != null) 'month': asked.$1!, if (asked.$2) 'mine': '1'});
    if (!ref.mounted || asked != (state.month, state.mine)) return; // the person already moved on
    switch (r) {
      case Ok(:final value):
        final a = CalendarAnswer(value);
        state = state.copyWith(month: a.month.isEmpty ? state.month : a.month, data: a, loaded: true, clearFailure: true, closed: false);
        unawaited(ref.read(kvStoreProvider).write(_key(asked.$1, asked.$2), value));
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 403);
    }
  }
}

final calendarProvider = NotifierProvider<CalendarController, CalendarState>(CalendarController.new);
