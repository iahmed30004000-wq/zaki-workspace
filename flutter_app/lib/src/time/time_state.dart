import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../chat/chat_state.dart' show reportIfSignedOut;
import '../i18n/company_day.dart';
import '../net/api_result.dart';
import '../projects/projects_state.dart' show Loaded, WriteOutcome;
import '../providers.dart';
import 'time_models.dart';
import 'time_repository.dart';

final timeRepositoryProvider = Provider<TimeRepository>((ref) => TimeRepository(ref.watch(workspaceApiProvider)));

/// The company's first and last day of the month that [today] («YYYY-MM-DD», the company's day) is in. Pure.
({String from, String to}) monthRange(String today) {
  final y = int.tryParse(today.substring(0, 4)) ?? DateTime.now().year;
  final m = int.tryParse(today.substring(5, 7)) ?? DateTime.now().month;
  final last = DateTime.utc(y, m + 1, 0).day;
  String two(int n) => n < 10 ? '0$n' : '$n';
  return (from: '$y-${two(m)}-01', to: '$y-${two(m)}-${two(last)}');
}

/// «وقتي اليوم». ⚠️ Time logged is a person's own record, so it is read live every time and never kept on the phone.
class MyTimeController extends Notifier<Loaded<MyTime>> {
  @override
  Loaded<MyTime> build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    return const Loaded<MyTime>();
  }

  TimeRepository get _repo => ref.read(timeRepositoryProvider);

  Future<void> refresh() async {
    final r = await _repo.mine();
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: value, loaded: true, clearFailure: true, closed: false);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 403 || failure.status == 404);
    }
  }

  Future<WriteOutcome> stop() async {
    final r = await _repo.stop();
    if (!ref.mounted) return const WriteOutcome();
    switch (r) {
      case Ok():
        await refresh();
        return const WriteOutcome();
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        return WriteOutcome(failure);
    }
  }
}

final myTimeProvider = NotifierProvider<MyTimeController, Loaded<MyTime>>(MyTimeController.new);

/// The report of the week (the site's default) or of the company's month.
class TimeReportController extends Notifier<Loaded<TimeReportAnswer>> {
  bool month = false;

  @override
  Loaded<TimeReportAnswer> build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    month = false;
    return const Loaded<TimeReportAnswer>();
  }

  Future<void> show({required bool month}) async {
    this.month = month;
    await refresh();
  }

  Future<void> refresh() async {
    String? from;
    String? to;
    if (month) {
      final zone = ref.read(myTimeProvider).data?.timeZone;
      final r = monthRange(dayInCompanyZone(DateTime.now(), zone));
      from = r.from;
      to = r.to;
    }
    final r = await ref.read(timeRepositoryProvider).report(from: from, to: to);
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: value, loaded: true, clearFailure: true, closed: false);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 403 || failure.status == 404);
    }
  }

  Future<WriteOutcome> delete(String entryId) async {
    final r = await ref.read(timeRepositoryProvider).delete(entryId);
    if (!ref.mounted) return const WriteOutcome();
    switch (r) {
      case Ok():
        unawaited(ref.read(myTimeProvider.notifier).refresh());
        await refresh();
        return const WriteOutcome();
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        return WriteOutcome(failure);
    }
  }
}

final timeReportProvider = NotifierProvider<TimeReportController, Loaded<TimeReportAnswer>>(TimeReportController.new);

/// One task's timer card: «ابدأ» / «وقّف». The site decides who may track (`canTrack`) and closes another running timer when this one starts.
class TaskTimeController extends Notifier<Loaded<TaskTime>> {
  TaskTimeController(this.taskId);
  final String taskId;

  @override
  Loaded<TaskTime> build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    return const Loaded<TaskTime>();
  }

  Future<void> refresh() async {
    final r = await ref.read(timeRepositoryProvider).ofTask(taskId);
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: value, loaded: true, clearFailure: true, closed: false);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        // 404: the company switched the feature off (or this person cannot track at all): the card is simply not there
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 403 || failure.status == 404);
    }
  }

  /// The timer that this start closed, when there was one (so the screen can say so).
  Future<({WriteOutcome out, TimeEntry? stopped})> start() async {
    final r = await ref.read(timeRepositoryProvider).start(taskId);
    if (!ref.mounted) return (out: const WriteOutcome(), stopped: null);
    switch (r) {
      case Ok(:final value):
        await refresh();
        unawaited(ref.read(myTimeProvider.notifier).refresh());
        return (out: const WriteOutcome(), stopped: value.stopped);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        return (out: WriteOutcome(failure), stopped: null);
    }
  }

  Future<WriteOutcome> stop() async {
    final r = await ref.read(timeRepositoryProvider).stop();
    if (!ref.mounted) return const WriteOutcome();
    switch (r) {
      case Ok():
        await refresh();
        unawaited(ref.read(myTimeProvider.notifier).refresh());
        return const WriteOutcome();
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        return WriteOutcome(failure);
    }
  }
}

final taskTimeProvider = NotifierProvider.family<TaskTimeController, Loaded<TaskTime>, String>(TaskTimeController.new);
