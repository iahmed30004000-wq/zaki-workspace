import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../chat/chat_state.dart' show reportIfSignedOut;
import '../net/api_result.dart';
import '../providers.dart';
import 'board_logic.dart';
import 'projects_models.dart';
import 'projects_repository.dart';

final projectsRepositoryProvider = Provider<ProjectsRepository>((ref) => ProjectsRepository(ref.watch(workspaceApiProvider)));

const String projectsCacheKey = 'projects';
String projectCacheKey(String id) => 'project:$id';
String boardCacheKey(String id) => 'board:$id';
const String goalsCacheKey = 'goals';

/// One screen's data as the phone holds it: the kept copy first, then the site's answer; [closed] is a section the owner closed for the person (403) or a thing that is gone (404).
class Loaded<T> {
  const Loaded({this.data, this.loaded = false, this.failure, this.closed = false});
  final T? data;
  final bool loaded;
  final ApiFailure? failure;
  final bool closed;

  Loaded<T> copyWith({T? data, bool? loaded, ApiFailure? failure, bool clearFailure = false, bool? closed}) =>
      Loaded<T>(data: data ?? this.data, loaded: loaded ?? this.loaded, failure: clearFailure ? null : (failure ?? this.failure), closed: closed ?? this.closed);
}

/// What a write said back: nothing (it went through), or why not.
class WriteOutcome {
  const WriteOutcome([this.failure, this.id]);
  final ApiFailure? failure;
  final String? id;
  bool get ok => failure == null;
}

// ── the projects of the space ───────────────────────────────────────────────────────────────────────────────

class ProjectsController extends Notifier<Loaded<ProjectsAnswer>> {
  @override
  Loaded<ProjectsAnswer> build() {
    final who = ref.watch(sessionProvider.select((s) => s.me?.id));
    if (who != null) unawaited(Future<void>.microtask(_start));
    return const Loaded<ProjectsAnswer>();
  }

  Future<void> _start() async {
    final cached = await ref.read(kvStoreProvider).read(projectsCacheKey);
    if (!ref.mounted) return;
    if (cached is Map<String, dynamic> && state.data == null) state = state.copyWith(data: ProjectsAnswer(cached), loaded: true);
    await refresh();
  }

  Future<void> refresh() async {
    final r = await ref.read(projectsRepositoryProvider).projects();
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: value, loaded: true, clearFailure: true, closed: false);
        unawaited(ref.read(kvStoreProvider).write(projectsCacheKey, value.json));
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 403);
    }
  }

  /// «مشروع جديد» in the space the person is in; the site decides whether they may.
  Future<WriteOutcome> create(String name) async {
    final space = state.data?.spaceId;
    if (space == null) return const WriteOutcome();
    final r = await ref.read(projectsRepositoryProvider).createProject(space, name);
    if (!ref.mounted) return const WriteOutcome();
    switch (r) {
      case Ok(:final value):
        unawaited(refresh());
        return WriteOutcome(null, value);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        return WriteOutcome(failure);
    }
  }
}

final projectsProvider = NotifierProvider<ProjectsController, Loaded<ProjectsAnswer>>(ProjectsController.new);

// ── one project ─────────────────────────────────────────────────────────────────────────────────────────────

class ProjectData {
  const ProjectData({this.project, this.timeline, this.milestones});
  final ProjectAnswer? project;
  final TimelineAnswer? timeline;
  final List<Milestone>? milestones;
}

class ProjectController extends Notifier<Loaded<ProjectData>> {
  ProjectController(this.id);
  final String id;

  @override
  Loaded<ProjectData> build() {
    final who = ref.watch(sessionProvider.select((s) => s.me?.id));
    if (who != null) unawaited(Future<void>.microtask(_start));
    return const Loaded<ProjectData>(data: ProjectData());
  }

  ProjectsRepository get _repo => ref.read(projectsRepositoryProvider);

  Future<void> _start() async {
    final cached = await ref.read(kvStoreProvider).read(projectCacheKey(id));
    if (!ref.mounted) return;
    if (cached is Map<String, dynamic> && state.data?.project == null) state = state.copyWith(data: ProjectData(project: ProjectAnswer(cached)), loaded: true);
    await refresh();
  }

  Future<void> refresh() async {
    final r = await _repo.project(id);
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: ProjectData(project: value, timeline: state.data?.timeline, milestones: state.data?.milestones), loaded: true, clearFailure: true, closed: false);
        unawaited(ref.read(kvStoreProvider).write(projectCacheKey(id), value.json));
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        if (failure.status == 403 || failure.status == 404) unawaited(ref.read(kvStoreProvider).remove(projectCacheKey(id)));
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 403 || failure.status == 404);
    }
  }

  Future<void> loadTimeline() async {
    final r = await _repo.timeline(id);
    if (!ref.mounted) return;
    if (r is Ok<TimelineAnswer>) state = state.copyWith(data: ProjectData(project: state.data?.project, timeline: r.value, milestones: state.data?.milestones));
  }

  Future<void> loadMilestones() async {
    final r = await _repo.milestones(id);
    if (!ref.mounted) return;
    if (r is Ok<List<Milestone>>) state = state.copyWith(data: ProjectData(project: state.data?.project, timeline: state.data?.timeline, milestones: r.value));
  }

  Future<WriteOutcome> addBoard(String name) async {
    final r = await _repo.createBoard(id, name);
    if (!ref.mounted) return const WriteOutcome();
    switch (r) {
      case Ok(:final value):
        unawaited(refresh());
        return WriteOutcome(null, value);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        return WriteOutcome(failure);
    }
  }

  Future<WriteOutcome> addMilestone(String name, String? day) async {
    final r = await _repo.createMilestone(id, name, day);
    if (!ref.mounted) return const WriteOutcome();
    switch (r) {
      case Ok():
        unawaited(loadMilestones());
        return const WriteOutcome();
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        return WriteOutcome(failure);
    }
  }

  Future<WriteOutcome> toggleMilestone(Milestone m) async {
    final r = await _repo.setMilestoneStatus(m.id, !m.done);
    if (!ref.mounted) return const WriteOutcome();
    switch (r) {
      case Ok():
        unawaited(loadMilestones());
        return const WriteOutcome();
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        return WriteOutcome(failure);
    }
  }
}

final projectProvider = NotifierProvider.family<ProjectController, Loaded<ProjectData>, String>(ProjectController.new);

// ── one board ───────────────────────────────────────────────────────────────────────────────────────────────

/// ONE BOARD: the columns and the cards. A drag is drawn at once ([BoardLogic.moved]) and sent through the site's move route; a refused move puts the board back as it was and says
/// why. A refresh that lands while a move is in flight (or that started before it) is dropped: it must not snap the card back.
class BoardController extends Notifier<Loaded<BoardAnswer>> {
  BoardController(this.id);
  final String id;
  int _moving = 0;
  int _moves = 0;

  @override
  Loaded<BoardAnswer> build() {
    final who = ref.watch(sessionProvider.select((s) => s.me?.id));
    if (who != null) unawaited(Future<void>.microtask(_start));
    return const Loaded<BoardAnswer>();
  }

  ProjectsRepository get _repo => ref.read(projectsRepositoryProvider);

  Future<void> _start() async {
    final cached = await ref.read(kvStoreProvider).read(boardCacheKey(id));
    if (!ref.mounted) return;
    if (cached is Map<String, dynamic> && state.data == null) state = state.copyWith(data: BoardAnswer(cached), loaded: true);
    await refresh();
  }

  Future<void> refresh() async {
    final asOf = _moves;
    final r = await _repo.board(id);
    if (!ref.mounted || _moving > 0 || asOf != _moves) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: value, loaded: true, clearFailure: true, closed: false);
        unawaited(ref.read(kvStoreProvider).write(boardCacheKey(id), value.json));
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        if (failure.status == 403 || failure.status == 404) unawaited(ref.read(kvStoreProvider).remove(boardCacheKey(id)));
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 403 || failure.status == 404);
    }
  }

  /// A card dropped into [toColumn] over the [overIndex]-th visible card (none: the end). Null when it went through (or there was nothing to send).
  Future<ApiFailure?> move(String cardId, String toColumn, int? overIndex) async {
    final board = state.data;
    if (board == null) return null;
    final before = board.cards;
    final card = before.where((c) => c.id == cardId).firstOrNull;
    if (card == null) return null;
    final index = BoardLogic.dropIndex(before, cardId, toColumn, overIndex);
    final done = board.columns.where((c) => c.id == toColumn).firstOrNull?.done ?? false;
    // dropped where it already was: nothing to send
    if (card.columnId == toColumn && (index == null || index == BoardLogic.column(before, toColumn).indexWhere((c) => c.id == cardId))) return null;
    state = state.copyWith(data: board.withCards(BoardLogic.moved(before, cardId, toColumn, index, done: done)));
    _moving++;
    _moves++;
    final r = await _repo.move(cardId, toColumn, index);
    _moving--;
    if (!ref.mounted) return null;
    ApiFailure? failure;
    if (r is Err<void>) {
      failure = r.failure;
      reportIfSignedOut(ref, failure);
      final now = state.data;
      if (now != null) state = state.copyWith(data: now.withCards(before));
    }
    if (_moving == 0) unawaited(refresh());
    return failure;
  }

  Future<WriteOutcome> addCard(String columnId, String title) async {
    final b = state.data;
    if (b == null) return const WriteOutcome();
    final r = await _repo.createCard(workspaceId: b.workspaceId, projectId: b.projectId, boardId: b.id, columnId: columnId, title: title);
    if (!ref.mounted) return const WriteOutcome();
    switch (r) {
      case Ok():
        unawaited(refresh());
        return const WriteOutcome();
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        return WriteOutcome(failure);
    }
  }

  Future<WriteOutcome> addColumn(String name) async {
    final r = await _repo.createColumn(id, name);
    if (!ref.mounted) return const WriteOutcome();
    switch (r) {
      case Ok():
        unawaited(refresh());
        return const WriteOutcome();
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        return WriteOutcome(failure);
    }
  }
}

final boardProvider = NotifierProvider.family<BoardController, Loaded<BoardAnswer>, String>(BoardController.new);

// ── «الأهداف» ───────────────────────────────────────────────────────────────────────────────────────────────

class GoalsController extends Notifier<Loaded<GoalsAnswer>> {
  @override
  Loaded<GoalsAnswer> build() {
    final who = ref.watch(sessionProvider.select((s) => s.me?.id));
    if (who != null) unawaited(Future<void>.microtask(_start));
    return const Loaded<GoalsAnswer>();
  }

  Future<void> _start() async {
    final cached = await ref.read(kvStoreProvider).read(goalsCacheKey);
    if (!ref.mounted) return;
    if (cached is Map<String, dynamic> && state.data == null) state = state.copyWith(data: GoalsAnswer(cached), loaded: true);
    await refresh();
  }

  Future<void> refresh() async {
    final r = await ref.read(projectsRepositoryProvider).goals();
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: value, loaded: true, clearFailure: true, closed: false);
        unawaited(ref.read(kvStoreProvider).write(goalsCacheKey, value.json));
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 403);
    }
  }

  /// The slider's final value (0–100) for a goal that is not computed from key results.
  Future<ApiFailure?> setProgress(String goalId, int value) async {
    final r = await ref.read(projectsRepositoryProvider).setGoalProgress(goalId, value);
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
}

final goalsProvider = NotifierProvider<GoalsController, Loaded<GoalsAnswer>>(GoalsController.new);
