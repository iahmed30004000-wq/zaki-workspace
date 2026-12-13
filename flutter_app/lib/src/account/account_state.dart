import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../chat/chat_state.dart' show reportIfSignedOut;
import '../net/api_result.dart';
import '../projects/projects_state.dart' show Loaded, WriteOutcome;
import '../providers.dart';
import 'account_models.dart';
import 'account_repository.dart';

final accountRepositoryProvider = Provider<AccountRepository>((ref) => AccountRepository(ref.watch(workspaceApiProvider)));

/// The devices signed in to the account. ⚠️ Read live every time; nothing of it is kept on the phone.
class SessionsController extends Notifier<Loaded<List<DeviceSession>>> {
  @override
  Loaded<List<DeviceSession>> build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    return const Loaded<List<DeviceSession>>();
  }

  Future<void> refresh() async {
    final r = await ref.read(accountRepositoryProvider).sessions();
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: value, loaded: true, clearFailure: true, closed: false);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 403);
    }
  }

  /// Ends one device. Ending THIS one signs the phone out (the site clears the cookie too).
  Future<WriteOutcome> end(DeviceSession s) async {
    final r = await ref.read(accountRepositoryProvider).endSession(s.id);
    if (!ref.mounted) return const WriteOutcome();
    switch (r) {
      case Ok():
        if (s.current) {
          await ref.read(sessionProvider.notifier).signOut();
        } else {
          await refresh();
        }
        return const WriteOutcome();
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        return WriteOutcome(failure);
    }
  }

  Future<WriteOutcome> logoutEverywhere() async {
    final r = await ref.read(accountRepositoryProvider).logoutEverywhere();
    if (!ref.mounted) return const WriteOutcome();
    switch (r) {
      case Ok():
        await ref.read(sessionProvider.notifier).signOut();
        return const WriteOutcome();
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        return WriteOutcome(failure);
    }
  }
}

final sessionsProvider = NotifierProvider<SessionsController, Loaded<List<DeviceSession>>>(SessionsController.new);

/// «إخفاء آخر ظهوري». ⚠️ Hiding one's own also hides everybody else's; 🔧 it is undone here at any time. `closed` = the feature is off for this person (nothing is drawn).
class LastSeenController extends Notifier<Loaded<bool>> {
  @override
  Loaded<bool> build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    return const Loaded<bool>();
  }

  Future<void> refresh() async {
    final r = await ref.read(accountRepositoryProvider).hideLastSeen();
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: value, loaded: true, clearFailure: true, closed: false);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 403 || failure.status == 404);
    }
  }

  Future<WriteOutcome> set(bool hide) async {
    final r = await ref.read(accountRepositoryProvider).setHideLastSeen(hide);
    if (!ref.mounted) return const WriteOutcome();
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: value, loaded: true, clearFailure: true);
        return const WriteOutcome();
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        return WriteOutcome(failure);
    }
  }
}

final lastSeenProvider = NotifierProvider<LastSeenController, Loaded<bool>>(LastSeenController.new);
