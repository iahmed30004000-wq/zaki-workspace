import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../chat/chat_state.dart' show reportIfSignedOut;
import '../net/api_result.dart';
import '../providers.dart';
import 'work_models.dart';
import 'work_repository.dart';

final workRepositoryProvider = Provider<WorkRepository>((ref) => WorkRepository(ref.watch(workspaceApiProvider)));

const String todayCacheKey = 'work-today';
String myWorkCacheKey(String tab) => 'work-my:$tab';
String sheetCacheKey(String id) => 'work-sheet:$id';

/// The six tabs of «مهامي», in the site's order (`MY_WORK_TABS`).
const List<String> myWorkTabs = <String>['today', 'overdue', 'upcoming', 'mine', 'created', 'completed'];

// ── «اليوم» ─────────────────────────────────────────────────────────────────────────────────────────────────

class TodayState {
  const TodayState({this.answer, this.loaded = false, this.refreshing = false, this.failure, this.reminders = const <Reminder>[], this.closed = false});

  final TodayAnswer? answer;

  /// The day was read once (from the phone or from the site): the screen can stop saying «جارٍ التحميل».
  final bool loaded;
  final bool refreshing;

  /// The last refresh failed (what is on screen is the last known day).
  final ApiFailure? failure;
  final List<Reminder> reminders;

  /// The person's grid closes the whole section (403): the screen says so instead of an empty day.
  final bool closed;

  TodayState copyWith({TodayAnswer? answer, bool? loaded, bool? refreshing, ApiFailure? failure, bool clearFailure = false, List<Reminder>? reminders, bool? closed}) => TodayState(
        answer: answer ?? this.answer,
        loaded: loaded ?? this.loaded,
        refreshing: refreshing ?? this.refreshing,
        failure: clearFailure ? null : (failure ?? this.failure),
        reminders: reminders ?? this.reminders,
        closed: closed ?? this.closed,
      );
}

/// THE DAY AS THE PHONE HOLDS IT: the kept copy first (the app opens offline), then the site's answer. A tick closes a task through the site's route and the
/// task leaves the strip at once; when the site refuses it comes back.
class TodayController extends Notifier<TodayState> {
  @override
  TodayState build() {
    // another person on the phone starts from nothing: this notifier is built again
    final who = ref.watch(sessionProvider.select((s) => s.me?.id));
    if (who != null) unawaited(Future<void>.microtask(_start));
    return const TodayState();
  }

  Future<void> _start() async {
    final cached = await ref.read(kvStoreProvider).read(todayCacheKey);
    if (!ref.mounted) return;
    if (cached is Map<String, dynamic> && state.answer == null) state = state.copyWith(answer: TodayAnswer(cached), loaded: true);
    await refresh();
  }

  Future<void> refresh() async {
    if (state.refreshing) return;
    state = state.copyWith(refreshing: true);
    final r = await ref.read(workRepositoryProvider).today();
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(answer: value, loaded: true, refreshing: false, clearFailure: true, closed: false);
        unawaited(ref.read(kvStoreProvider).write(todayCacheKey, value.json));
        if (value.remindersOn) unawaited(_loadReminders());
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(refreshing: false, loaded: true, failure: failure, closed: failure.status == 403);
    }
  }

  Future<void> _loadReminders() async {
    final r = await ref.read(workRepositoryProvider).reminders();
    if (!ref.mounted) return;
    if (r is Ok<List<Reminder>>) state = state.copyWith(reminders: r.value);
  }

  /// «خلّصتها» on a task of the strip. Null when it went through; the failure when the site refused (the task is back).
  Future<ApiFailure?> complete(String taskId) async {
    final before = state.answer;
    if (before != null) state = state.copyWith(answer: before.without(taskId));
    final r = await ref.read(workRepositoryProvider).complete(taskId, true);
    if (!ref.mounted) return null;
    switch (r) {
      case Ok():
        unawaited(refresh());
        return null;
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        if (before != null) state = state.copyWith(answer: before);
        return failure;
    }
  }

  /// «أضف مهمّة»: into the target the site's quick add offers (the person is the assignee), due [dueDate] (an instant the site gave: today or tomorrow) or never.
  Future<ApiFailure?> quickAdd(String title, QuickTarget target, {String? dueDate}) async {
    final qa = state.answer?.quickAdd;
    final r = await ref.read(workRepositoryProvider).create(workspaceId: target.workspaceId, projectId: target.projectId, boardId: target.boardId, title: title, assigneeId: qa?.assigneeId, dueDate: dueDate);
    if (!ref.mounted) return null;
    switch (r) {
      case Ok():
        unawaited(refresh());
        return null;
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        return failure;
    }
  }

  Future<void> dismissReminder(String id) async {
    final before = state.reminders;
    state = state.copyWith(reminders: <Reminder>[for (final r in before) if (r.id != id) r]);
    final r = await ref.read(workRepositoryProvider).dismissReminder(id);
    if (!ref.mounted) return;
    if (r is Err<void>) state = state.copyWith(reminders: before);
  }
}

final todayProvider = NotifierProvider<TodayController, TodayState>(TodayController.new);

// ── «مهامي» ─────────────────────────────────────────────────────────────────────────────────────────────────

class MyWorkState {
  const MyWorkState({this.tab = 'today', this.byTab = const <String, MyWorkAnswer>{}, this.counts = const <String, int>{}, this.loaded = const <String>{}, this.failure, this.closed = false});

  final String tab;
  final Map<String, MyWorkAnswer> byTab;

  /// The count of every tab, from the newest answer of any of them.
  final Map<String, int> counts;
  final Set<String> loaded;
  final ApiFailure? failure;
  final bool closed;

  MyWorkAnswer? get answer => byTab[tab];

  MyWorkState copyWith({String? tab, Map<String, MyWorkAnswer>? byTab, Map<String, int>? counts, Set<String>? loaded, ApiFailure? failure, bool clearFailure = false, bool? closed}) => MyWorkState(
        tab: tab ?? this.tab,
        byTab: byTab ?? this.byTab,
        counts: counts ?? this.counts,
        loaded: loaded ?? this.loaded,
        failure: clearFailure ? null : (failure ?? this.failure),
        closed: closed ?? this.closed,
      );
}

/// «مهامي»: the six tabs, each kept on the phone and read again when it is opened. A tick closes or reopens a task through the site's route.
class MyWorkController extends Notifier<MyWorkState> {
  @override
  MyWorkState build() {
    final who = ref.watch(sessionProvider.select((s) => s.me?.id));
    if (who != null) unawaited(Future<void>.microtask(() => show(state.tab)));
    return const MyWorkState();
  }

  Future<void> show(String tab) async {
    state = state.copyWith(tab: tab, clearFailure: true);
    final cached = await ref.read(kvStoreProvider).read(myWorkCacheKey(tab));
    if (!ref.mounted) return;
    if (cached is Map<String, dynamic> && state.byTab[tab] == null) {
      final answer = MyWorkAnswer(cached);
      state = state.copyWith(byTab: <String, MyWorkAnswer>{...state.byTab, tab: answer}, counts: answer.counts, loaded: <String>{...state.loaded, tab});
    }
    await refresh();
  }

  Future<void> refresh() async {
    final tab = state.tab;
    final r = await ref.read(workRepositoryProvider).myWork(tab);
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(byTab: <String, MyWorkAnswer>{...state.byTab, tab: value}, counts: value.counts, loaded: <String>{...state.loaded, tab}, clearFailure: true, closed: false);
        unawaited(ref.read(kvStoreProvider).write(myWorkCacheKey(tab), value.json));
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: <String>{...state.loaded, tab}, failure: failure, closed: failure.status == 403);
    }
  }

  /// A tick: drawn at once, put back when the site refuses. Null when it went through.
  Future<ApiFailure?> toggle(String taskId, bool done) async {
    final tab = state.tab;
    final before = state.byTab[tab];
    if (before != null) state = state.copyWith(byTab: <String, MyWorkAnswer>{...state.byTab, tab: before.withDone(taskId, done)});
    final r = await ref.read(workRepositoryProvider).complete(taskId, done);
    if (!ref.mounted) return null;
    switch (r) {
      case Ok():
        unawaited(refresh());
        return null;
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        if (before != null) state = state.copyWith(byTab: <String, MyWorkAnswer>{...state.byTab, tab: before});
        return failure;
    }
  }
}

final myWorkProvider = NotifierProvider<MyWorkController, MyWorkState>(MyWorkController.new);

// ── one task ────────────────────────────────────────────────────────────────────────────────────────────────

class TaskState {
  const TaskState({this.sheet, this.loaded = false, this.failure, this.gone = false, this.busy = false});

  final TaskSheet? sheet;
  final bool loaded;
  final ApiFailure? failure;

  /// 404 or 403: the task is gone or no longer the person's to read.
  final bool gone;
  final bool busy;

  TaskState copyWith({TaskSheet? sheet, bool? loaded, ApiFailure? failure, bool clearFailure = false, bool? gone, bool? busy}) => TaskState(
        sheet: sheet ?? this.sheet,
        loaded: loaded ?? this.loaded,
        failure: clearFailure ? null : (failure ?? this.failure),
        gone: gone ?? this.gone,
        busy: busy ?? this.busy,
      );
}

/// What a change of the task said back: nothing (it went through), why not, or that it was only a request to somebody of a higher rank.
class TaskOutcome {
  const TaskOutcome({this.failure, this.asked = false});
  final ApiFailure? failure;
  final bool asked;
  bool get ok => failure == null;
}

/// ONE TASK as its page shows it: the sheet from the site (the phone's copy first), and every change through the task's own routes. After a change the sheet is read
/// again: the site is the truth.
class TaskController extends Notifier<TaskState> {
  TaskController(this.id);
  final String id;

  @override
  TaskState build() {
    final who = ref.watch(sessionProvider.select((s) => s.me?.id));
    if (who != null) unawaited(Future<void>.microtask(_start));
    return const TaskState();
  }

  WorkRepository get _repo => ref.read(workRepositoryProvider);

  Future<void> _start() async {
    final cached = await ref.read(kvStoreProvider).read(sheetCacheKey(id));
    if (!ref.mounted) return;
    if (cached is Map<String, dynamic> && state.sheet == null) state = state.copyWith(sheet: TaskSheet(cached), loaded: true);
    await refresh();
  }

  Future<void> refresh() async {
    final r = await _repo.sheet(id);
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(sheet: value, loaded: true, clearFailure: true, gone: false);
        unawaited(ref.read(kvStoreProvider).write(sheetCacheKey(id), value.json));
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        if (failure.status == 404 || failure.status == 403) {
          // gone, or no longer the person's to read: what the phone kept of it goes too
          unawaited(ref.read(kvStoreProvider).remove(sheetCacheKey(id)));
          state = TaskState(loaded: true, failure: failure, gone: true);
        } else {
          state = state.copyWith(loaded: true, failure: failure);
        }
    }
  }

  Future<TaskOutcome> _act(Future<ApiResult<Object?>> Function() write) async {
    state = state.copyWith(busy: true);
    final r = await write();
    if (!ref.mounted) return const TaskOutcome();
    state = state.copyWith(busy: false);
    switch (r) {
      case Ok(:final value):
        await refresh();
        return TaskOutcome(asked: value == true);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        return TaskOutcome(failure: failure);
    }
  }

  Future<TaskOutcome> complete(bool done) => _act(() => _repo.complete(id, done));
  Future<TaskOutcome> move(String columnId) => _act(() => _repo.move(id, columnId));
  Future<TaskOutcome> priority(String p) => _act(() => _repo.patch(id, <String, Object?>{'priority': p}));
  /// «مين بيشوفها؟»: `SPACE` (all of the space) or `PARTICIPANTS` (the people on it only). Going public is always confirmed (`confirmPublic`), as the site asks when the task came from a private talk.
  Future<TaskOutcome> visibility(String v) => _act(() => _repo.patch(id, <String, Object?>{'visibility': v, if (v == 'SPACE') 'confirmPublic': true}));
  Future<TaskOutcome> pin(bool pinned) => _act(() => _repo.pin(id, pinned));
  Future<TaskOutcome> rename(String title) => _act(() => _repo.patch(id, <String, Object?>{'title': title.trim()}));
  Future<TaskOutcome> describe(String text) => _act(() => _repo.patch(id, <String, Object?>{'description': text}));

  /// A plain day «YYYY-MM-DD» (the company's noon, as the site's date box), or none.
  Future<TaskOutcome> due(DateTime? day) => _act(() => _repo.patch(id, <String, Object?>{'dueDate': day == null ? null : dayText(day)}));

  /// «لمين»: the first is the primary. Somebody of a higher rank is only ASKED — the outcome says so.
  Future<TaskOutcome> assign(List<String> ids) => _act(() => _repo.patch(id, <String, Object?>{'assigneeIds': ids}));
  Future<TaskOutcome> addStep(String title) => _act(() => _repo.addStep(id, title));
  Future<TaskOutcome> tickStep(String stepId, bool done) => _act(() => _repo.tickStep(id, stepId, done));
  Future<TaskOutcome> deleteStep(String stepId) => _act(() => _repo.deleteStep(id, stepId));
  Future<TaskOutcome> comment(String body) => _act(() => _repo.comment(id, body));
  Future<TaskOutcome> deleteComment(String commentId) => _act(() => _repo.deleteComment(id, commentId));
  Future<TaskOutcome> accept(String requestId) => _act(() => _repo.acceptRequest(id, requestId));
  Future<TaskOutcome> giveBack(String requestId, String reason) => _act(() => _repo.returnRequest(id, requestId, reason));

  /// «ذكّرني»: a moment of the person's choice on their phone's clock, sent as an instant.
  Future<TaskOutcome> remind(String title, DateTime at) => _act(() => _repo.addReminder(title: title, dueAt: at.toUtc().toIso8601String(), taskId: id));
}

/// «YYYY-MM-DD» of a day, the shape the site's date box sends.
String dayText(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

final taskProvider = NotifierProvider.family<TaskController, TaskState, String>(TaskController.new);
