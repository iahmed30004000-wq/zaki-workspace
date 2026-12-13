import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'config/app_config.dart';
import 'crash/crash_store.dart';
import 'lock/app_lock.dart';
import 'net/workspace_api.dart';
import 'store/kv_store.dart';

/// What the app is built with. Each is overridden at start (`bootstrap.dart`) with the real thing, and in tests with a stand-in:
/// reading one that was not overridden is a programming error, loudly.
final appConfigProvider = Provider<AppConfig>((ref) => throw UnimplementedError('appConfigProvider is overridden at start'));
final workspaceApiProvider = Provider<WorkspaceApi>((ref) => throw UnimplementedError('workspaceApiProvider is overridden at start'));
final crashStoreProvider = Provider<CrashStore>((ref) => throw UnimplementedError('crashStoreProvider is overridden at start'));
final lockStoreProvider = Provider<LockStore>((ref) => throw UnimplementedError('lockStoreProvider is overridden at start'));
final authenticatorProvider = Provider<Authenticator>((ref) => throw UnimplementedError('authenticatorProvider is overridden at start'));

/// What the phone keeps for the next opening (the chat list, the newest page of a conversation, the outbox). The app writes files; a test uses memory.
final kvStoreProvider = Provider<KvStore>((ref) => throw UnimplementedError('kvStoreProvider is overridden at start'));
