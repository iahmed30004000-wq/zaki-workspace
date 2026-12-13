import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../chat/chat_state.dart' show reportIfSignedOut;
import '../net/api_result.dart';
import '../projects/projects_state.dart' show Loaded, WriteOutcome;
import '../providers.dart';
import 'ideas_models.dart';
import 'ideas_repository.dart';

final ideasRepositoryProvider = Provider<IdeasRepository>((ref) => IdeasRepository(ref.watch(workspaceApiProvider)));

const String ideasCacheKey = 'ideas';

/// The ideas: the kept copy first, then the site's answer. A vote, a status step and a share are drawn at once and put back when the site refuses.
class IdeasController extends Notifier<Loaded<List<Idea>>> {
  @override
  Loaded<List<Idea>> build() {
    final who = ref.watch(sessionProvider.select((s) => s.me?.id));
    if (who != null) unawaited(Future<void>.microtask(_start));
    return const Loaded<List<Idea>>();
  }

  IdeasRepository get _repo => ref.read(ideasRepositoryProvider);

  Future<void> _start() async {
    final cached = await ref.read(kvStoreProvider).read(ideasCacheKey);
    if (!ref.mounted) return;
    if (cached is Map<String, dynamic> && cached['ideas'] is List && state.data == null) {
      state = state.copyWith(data: <Idea>[for (final m in (cached['ideas'] as List).whereType<Map<String, dynamic>>()) Idea(m)], loaded: true);
    }
    await refresh();
  }

  Future<void> refresh() async {
    final r = await _repo.list();
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: value, loaded: true, clearFailure: true, closed: false);
        unawaited(ref.read(kvStoreProvider).write(ideasCacheKey, <String, dynamic>{'ideas': <Object?>[for (final i in value) i.json]}));
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 403);
    }
  }

  Future<WriteOutcome> create(String title, String? description) async {
    final r = await _repo.create(title, description);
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

  /// Replaces one idea in the list (the drawn answer), or restores the whole list.
  void _swap(String id, Idea Function(Idea) change) {
    final list = state.data;
    if (list == null) return;
    state = state.copyWith(data: <Idea>[for (final i in list) i.id == id ? change(i) : i]);
  }

  Future<WriteOutcome> _optimistic(String id, Idea Function(Idea) change, Future<ApiResult<Object?>> Function() send) async {
    final before = state.data;
    if (before == null) return const WriteOutcome();
    _swap(id, change);
    final r = await send();
    if (!ref.mounted) return const WriteOutcome();
    switch (r) {
      case Ok():
        return const WriteOutcome();
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(data: before);
        return WriteOutcome(failure);
    }
  }

  Future<WriteOutcome> vote(String id) async {
    final mine = state.data?.where((i) => i.id == id).firstOrNull?.votedByMe ?? false;
    return _optimistic(id, (i) => i.withVote(!mine), () async => switch (await _repo.vote(id)) { Ok(:final value) => Ok<Object?>(value), Err(:final failure) => Err<Object?>(failure) });
  }

  Future<WriteOutcome> setStatus(String id, String status) => _optimistic(id, (i) => i.withStatus(status), () async => switch (await _repo.setStatus(id, status)) { Ok() => const Ok<Object?>(null), Err(:final failure) => Err<Object?>(failure) });

  Future<WriteOutcome> share(String id, bool shared) => _optimistic(id, (i) => i.withShared(shared), () async => switch (await _repo.share(id, shared)) { Ok() => const Ok<Object?>(null), Err(:final failure) => Err<Object?>(failure) });

  Future<WriteOutcome> delete(String id) async {
    final r = await _repo.delete(id);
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

final ideasProvider = NotifierProvider<IdeasController, Loaded<List<Idea>>>(IdeasController.new);
