import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../chat/chat_state.dart' show reportIfSignedOut;
import '../net/api_result.dart';
import '../projects/projects_state.dart' show Loaded, WriteOutcome;
import '../providers.dart';
import 'approvals_models.dart';
import 'approvals_repository.dart';

final approvalsRepositoryProvider = Provider<ApprovalsRepository>((ref) => ApprovalsRepository(ref.watch(workspaceApiProvider)));

const List<String> approvalViews = <String>['waiting', 'mine', 'all'];

/// One of the three lists: the kept copy first, then the site's answer. `all` is the owner's and a space manager's; anybody else gets 403 and the screen says so.
class ApprovalsController extends Notifier<Loaded<List<ApprovalItem>>> {
  ApprovalsController(this.view);
  final String view;

  String get _key => 'approvals:$view';

  @override
  Loaded<List<ApprovalItem>> build() {
    final who = ref.watch(sessionProvider.select((s) => s.me?.id));
    if (who != null) unawaited(Future<void>.microtask(_start));
    return const Loaded<List<ApprovalItem>>();
  }

  Future<void> _start() async {
    final cached = await ref.read(kvStoreProvider).read(_key);
    if (!ref.mounted) return;
    if (cached is Map<String, dynamic> && cached['approvals'] is List && state.data == null) {
      state = state.copyWith(data: <ApprovalItem>[for (final m in (cached['approvals'] as List).whereType<Map<String, dynamic>>()) ApprovalItem(m)], loaded: true);
    }
    await refresh();
  }

  Future<void> refresh() async {
    final r = await ref.read(approvalsRepositoryProvider).list(view);
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: value, loaded: true, clearFailure: true, closed: false);
        unawaited(ref.read(kvStoreProvider).write(_key, <String, dynamic>{'approvals': <Object?>[for (final a in value) a.json]}));
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 403 || failure.status == 404);
    }
  }
}

final approvalsProvider = NotifierProvider.family<ApprovalsController, Loaded<List<ApprovalItem>>, String>(ApprovalsController.new);

/// One request: its chain, its files and what the person may do now (the site checks again on every action).
class ApprovalController extends Notifier<Loaded<ApprovalDetail>> {
  ApprovalController(this.id);
  final String id;

  @override
  Loaded<ApprovalDetail> build() {
    final who = ref.watch(sessionProvider.select((s) => s.me?.id));
    if (who != null) unawaited(Future<void>.microtask(refresh));
    return const Loaded<ApprovalDetail>();
  }

  ApprovalsRepository get _repo => ref.read(approvalsRepositoryProvider);

  Future<void> refresh() async {
    final r = await _repo.detail(id);
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: value, loaded: true, clearFailure: true, closed: false);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 403 || failure.status == 404);
    }
  }

  Future<WriteOutcome> _after(ApiResult<void> r) async {
    if (!ref.mounted) return const WriteOutcome();
    switch (r) {
      case Ok():
        await refresh();
        if (ref.mounted) ref.invalidate(approvalsProvider);
        return const WriteOutcome();
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        // someone decided first (409): show what is true now
        if (failure.status == 409) unawaited(refresh());
        return WriteOutcome(failure);
    }
  }

  Future<WriteOutcome> decide(String decision, String? reason) async => _after(await _repo.decide(id, decision, reason));

  Future<WriteOutcome> cancel() async => _after(await _repo.cancel(id));
}

final approvalProvider = NotifierProvider.family<ApprovalController, Loaded<ApprovalDetail>, String>(ApprovalController.new);
