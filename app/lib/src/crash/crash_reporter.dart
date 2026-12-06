import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../net/api_result.dart';
import '../providers.dart';
import 'crash_store.dart';
import 'safe_trace.dart';

/// What the report says about this build and phone.
class AppInfo {
  const AppInfo({required this.version, required this.versionCode, required this.device, required this.osVersion});
  final String version;
  final int versionCode;
  final String device;
  final String osVersion;
}

final appInfoProvider = Provider<AppInfo>((ref) => throw UnimplementedError('appInfoProvider is overridden at start'));

class CrashReporter {
  CrashReporter({required this.store, required this.info, required this.send, DateTime Function()? now}) : _now = now ?? DateTime.now;

  final CrashStore store;
  final AppInfo info;

  /// Sends up to 20 reports; the server's answer decides whether they are deleted.
  final Future<ApiResult<void>> Function(List<Map<String, Object?>> reports) send;
  final DateTime Function() _now;
  bool _uploading = false;

  /// Writes one report (a file, at once). The message is never the error's own text: only its class.
  void record(String kind, Object error, StackTrace? trace, {String? where}) {
    store.record(ClientErrorReport(
      kind: kind,
      message: SafeTrace.headline(error, where: where),
      stack: SafeTrace.stack(trace),
      screen: store.currentScreen,
      appVersion: info.version,
      versionCode: info.versionCode,
      device: info.device,
      osVersion: info.osVersion,
      occurredAt: _now().toUtc().toIso8601String(),
    ));
  }

  /// Sends what is kept. Safe to call often: one upload at a time; a refusal or a lost connection keeps the files for the next time.
  Future<void> uploadPending() async {
    if (_uploading) return;
    _uploading = true;
    try {
      final batch = store.pending();
      if (batch.isEmpty) return;
      final r = await send(batch.map((e) => e.value.toJson()).toList());
      if (r is Ok<void>) {
        for (final e in batch) {
          try {
            e.key.deleteSync();
          } catch (_) {}
        }
      }
    } finally {
      _uploading = false;
    }
  }

  /// Catches what Flutter and the platform report: framework errors, async errors nobody awaited. Call once, before `runApp`.
  void install() {
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      record('ERROR', details.exception, details.stack, where: 'flutter');
      previous?.call(details);
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      record('CRASH', error, stack, where: 'platform');
      return true;
    };
  }
}

AppInfo appInfoOf({required String version, required int versionCode}) => AppInfo(
      version: version,
      versionCode: versionCode,
      device: Platform.operatingSystem,
      osVersion: Platform.operatingSystemVersion.length > 60 ? Platform.operatingSystemVersion.substring(0, 60) : Platform.operatingSystemVersion,
    );

final crashReporterProvider = Provider<CrashReporter>((ref) {
  final api = ref.watch(workspaceApiProvider);
  return CrashReporter(store: ref.watch(crashStoreProvider), info: ref.watch(appInfoProvider), send: api.sendClientErrors);
});
