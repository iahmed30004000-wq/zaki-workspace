import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../chat/chat_state.dart' show reportIfSignedOut;
import '../net/api_result.dart';
import '../projects/projects_state.dart' show Loaded, WriteOutcome;
import '../providers.dart';
import 'checkins_models.dart';
import 'checkins_repository.dart';

final checkinsRepositoryProvider = Provider<CheckinsRepository>((ref) => CheckinsRepository(ref.watch(workspaceApiProvider)));

/// Today's round. ⚠️ The answers are the team's words and the owner and the space's manager read them all, so nothing of it is kept on the phone: it is read live every time and gone with the session.
class CheckinsController extends Notifier<Loaded<CheckinsToday>> {
  @override
  Loaded<CheckinsToday> build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    return const Loaded<CheckinsToday>();
  }

  CheckinsRepository get _repo => ref.read(checkinsRepositoryProvider);

  Future<void> refresh() async {
    final r = await _repo.today();
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: value, loaded: true, clearFailure: true, closed: false);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 403 || failure.status == 404);
    }
  }

  Future<WriteOutcome> answer(List<String> answers, List<String> taskIds) async {
    final r = await _repo.answer(answers, taskIds);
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

  Future<WriteOutcome> excuse(bool on) async {
    final r = await _repo.excuse(on);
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

final checkinsProvider = NotifierProvider<CheckinsController, Loaded<CheckinsToday>>(CheckinsController.new);

/// The past rounds (read live, like today's).
class CheckinsHistoryController extends Notifier<Loaded<List<HistoryRound>>> {
  @override
  Loaded<List<HistoryRound>> build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    return const Loaded<List<HistoryRound>>();
  }

  Future<void> refresh() async {
    final r = await ref.read(checkinsRepositoryProvider).history();
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: value, loaded: true, clearFailure: true, closed: false);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 403 || failure.status == 404);
    }
  }
}

final checkinsHistoryProvider = NotifierProvider<CheckinsHistoryController, Loaded<List<HistoryRound>>>(CheckinsHistoryController.new);
