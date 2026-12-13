import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../chat/chat_state.dart' show reportIfSignedOut;
import '../net/api_result.dart';
import '../projects/projects_state.dart' show Loaded;
import '../providers.dart';
import 'notifications_models.dart';
import 'notifications_repository.dart';

final notificationsRepositoryProvider = Provider<NotificationsRepository>((ref) => NotificationsRepository(ref.watch(workspaceApiProvider)));

const String notificationsCacheKey = 'notifications';

/// The bell: the kept copy first, then the site's answer. A read mark or a delete is drawn at once and put back when the site refuses; the unread number is the site's own
/// count, kept in step by the same changes.
class NotificationsController extends Notifier<Loaded<NotificationsAnswer>> {
  @override
  Loaded<NotificationsAnswer> build() {
    final who = ref.watch(sessionProvider.select((s) => s.me?.id));
    if (who != null) unawaited(Future<void>.microtask(_start));
    return const Loaded<NotificationsAnswer>();
  }

  NotificationsRepository get _repo => ref.read(notificationsRepositoryProvider);

  Future<void> _start() async {
    final cached = await ref.read(kvStoreProvider).read(notificationsCacheKey);
    if (!ref.mounted) return;
    if (cached is Map<String, dynamic> && state.data == null) state = state.copyWith(data: NotificationsAnswer(cached), loaded: true);
    await refresh();
  }

  Future<void> refresh() async {
    final r = await _repo.list();
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: value, loaded: true, clearFailure: true, closed: false);
        unawaited(ref.read(kvStoreProvider).write(notificationsCacheKey, value.json));
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 403);
    }
  }

  void _keep() {
    final a = state.data;
    if (a != null) unawaited(ref.read(kvStoreProvider).write(notificationsCacheKey, a.json));
  }

  /// One notification read (a tap on it). Nothing to do for one that already is.
  Future<void> read(String id) async {
    final a = state.data;
    if (a == null) return;
    final target = a.items.where((i) => i.id == id && i.unread).firstOrNull;
    if (target == null) return;
    final now = DateTime.now();
    state = state.copyWith(data: a.withItems(<NotificationItem>[for (final i in a.items) i.id == id ? i.asRead(now) : i], (a.unreadCount - 1).clamp(0, 1 << 30)));
    final r = await _repo.markRead(ids: <String>[id]);
    if (!ref.mounted) return;
    if (r is Err<void>) {
      reportIfSignedOut(ref, r.failure);
      state = state.copyWith(data: a);
    } else {
      _keep();
    }
  }

  /// «تحديد الكل كمقروء»; the answer is false when the site refused (and the list is back as it was).
  Future<bool> readAll() async {
    final a = state.data;
    if (a == null) return true;
    final now = DateTime.now();
    state = state.copyWith(data: a.withItems(<NotificationItem>[for (final i in a.items) i.unread ? i.asRead(now) : i], 0));
    final r = await _repo.markRead();
    if (!ref.mounted) return true;
    if (r is Err<void>) {
      reportIfSignedOut(ref, r.failure);
      state = state.copyWith(data: a);
      return false;
    }
    _keep();
    return true;
  }

  Future<ApiFailure?> delete(String id) async {
    final a = state.data;
    if (a == null) return null;
    final gone = a.items.where((i) => i.id == id).firstOrNull;
    if (gone == null) return null;
    state = state.copyWith(data: a.withItems(<NotificationItem>[for (final i in a.items) if (i.id != id) i], gone.unread ? (a.unreadCount - 1).clamp(0, 1 << 30) : a.unreadCount));
    final r = await _repo.delete(id);
    if (!ref.mounted) return null;
    if (r is Err<void>) {
      reportIfSignedOut(ref, r.failure);
      state = state.copyWith(data: a);
      return r.failure;
    }
    _keep();
    return null;
  }
}

final notificationsProvider = NotifierProvider<NotificationsController, Loaded<NotificationsAnswer>>(NotificationsController.new);
