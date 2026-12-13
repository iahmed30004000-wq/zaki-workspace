import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../chat/chat_state.dart' show reportIfSignedOut;
import '../net/api_result.dart';
import '../projects/projects_state.dart' show Loaded, WriteOutcome;
import '../providers.dart';
import 'tickets_models.dart';
import 'tickets_repository.dart';

final ticketsRepositoryProvider = Provider<TicketsRepository>((ref) => TicketsRepository(ref.watch(workspaceApiProvider)));

const String ticketsCacheKey = 'tickets:mine';

class TicketsController extends Notifier<Loaded<List<TicketRow>>> {
  @override
  Loaded<List<TicketRow>> build() {
    final who = ref.watch(sessionProvider.select((s) => s.me?.id));
    if (who != null) unawaited(Future<void>.microtask(_start));
    return const Loaded<List<TicketRow>>();
  }

  Future<void> _start() async {
    final cached = await ref.read(kvStoreProvider).read(ticketsCacheKey);
    if (!ref.mounted) return;
    if (cached is Map<String, dynamic> && cached['tickets'] is List && state.data == null) {
      state = state.copyWith(data: <TicketRow>[for (final m in (cached['tickets'] as List).whereType<Map<String, dynamic>>()) TicketRow(m)], loaded: true);
    }
    await refresh();
  }

  Future<void> refresh() async {
    final r = await ref.read(ticketsRepositoryProvider).mine();
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: value, loaded: true, clearFailure: true, closed: false);
        unawaited(ref.read(kvStoreProvider).write(ticketsCacheKey, <String, dynamic>{'tickets': <Object?>[for (final t in value) t.json]}));
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 403);
    }
  }
}

final ticketsProvider = NotifierProvider<TicketsController, Loaded<List<TicketRow>>>(TicketsController.new);

/// One ticket: a status change and a comment are drawn at once and put back when the site refuses.
class TicketController extends Notifier<Loaded<TicketDetail>> {
  TicketController(this.id);
  final String id;

  @override
  Loaded<TicketDetail> build() {
    final who = ref.watch(sessionProvider.select((s) => s.me?.id));
    if (who != null) unawaited(Future<void>.microtask(refresh));
    return const Loaded<TicketDetail>();
  }

  TicketsRepository get _repo => ref.read(ticketsRepositoryProvider);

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

  Future<WriteOutcome> setStatus(String status) async {
    final before = state.data;
    if (before == null) return const WriteOutcome();
    state = state.copyWith(data: before.withStatus(status));
    final r = await _repo.setStatus(id, status);
    if (!ref.mounted) return const WriteOutcome();
    switch (r) {
      case Ok():
        unawaited(ref.read(ticketsProvider.notifier).refresh());
        return const WriteOutcome();
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(data: before);
        return WriteOutcome(failure);
    }
  }

  Future<WriteOutcome> comment(String body) async {
    final r = await _repo.comment(id, body);
    if (!ref.mounted) return const WriteOutcome();
    switch (r) {
      case Ok(:final value):
        final now = state.data;
        if (now != null && value.isNotEmpty) state = state.copyWith(data: now.withComment(value));
        return const WriteOutcome();
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        return WriteOutcome(failure);
    }
  }
}

final ticketProvider = NotifierProvider.family<TicketController, Loaded<TicketDetail>, String>(TicketController.new);
