import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zaki_workspace/src/crash/crash_reporter.dart';
import 'package:zaki_workspace/src/crash/crash_store.dart';
import 'package:zaki_workspace/src/crash/safe_trace.dart';
import 'package:zaki_workspace/src/net/api_result.dart';

const info = AppInfo(version: '5.0.0', versionCode: 100, device: 'android', osVersion: 'Android 14');

ClientErrorReport report([String kind = 'ERROR']) => ClientErrorReport(kind: kind, message: 'FormatException', appVersion: '5.0.0', occurredAt: '2026-12-06T10:00:00Z');

Directory tmp() {
  final d = Directory.systemTemp.createTempSync('zk-crash-test-');
  addTearDown(() => d.deleteSync(recursive: true));
  return d;
}

void main() {
  group('what may leave the phone', () {
    test('the class of an error and its code frames, never its message', () {
      final error = FormatException('the person typed: secret-value-123');
      final trace = StackTrace.fromString('#0 main (file:///app/main.dart:10:3)\n#1 run (file:///app/run.dart:5:1)\n');
      expect(SafeTrace.headline(error, where: 'zone'), 'FormatException [zone]');
      expect(SafeTrace.headline(error), isNot(contains('secret')));
      expect(SafeTrace.stack(trace), contains('#0 main'));
    });
    test('a long stack is cut at 40 frames', () {
      final long = StackTrace.fromString(List.generate(100, (i) => '#$i f (file:///a.dart:$i:1)').join('\n'));
      expect(SafeTrace.stack(long).split('\n'), hasLength(40));
    });
  });

  group('the store', () {
    test('keeps a report as a file and reads it back', () {
      final store = CrashStore(tmp());
      store.record(report());
      expect(store.count(), 1);
      expect(store.pending().single.value.kind, 'ERROR');
    });
    test('keeps at most 50: a crash loop cannot fill the phone', () {
      final store = CrashStore(tmp());
      for (var i = 0; i < 60; i++) {
        store.record(report());
      }
      expect(store.count(), CrashStore.maxFiles);
    });
    test('a damaged file is dropped, not a crash', () {
      final dir = tmp();
      File('${dir.path}/0-bad.json').writeAsStringSync('{not json');
      final store = CrashStore(dir);
      expect(store.pending(), isEmpty);
      expect(store.count(), 0);
    });
    test('the sizes are capped to what the server accepts', () {
      final json = ClientErrorReport(kind: 'CRASH', message: 'm' * 5000, stack: 's' * 20000, screen: 'x' * 200, appVersion: 'v' * 100, device: 'd' * 300, osVersion: 'o' * 100, occurredAt: 't' * 100).toJson();
      expect((json['message'] as String).length, 2000);
      expect((json['stack'] as String).length, 16000);
      expect((json['screen'] as String).length, 80);
      expect((json['appVersion'] as String).length, 40);
      expect((json['device'] as String).length, 120);
      expect((json['osVersion'] as String).length, 60);
      expect(json['kind'], anyOf('CRASH', 'ANR', 'ERROR'));
    });
  });

  group('the reporter', () {
    CrashReporter reporter(CrashStore store, Future<ApiResult<void>> Function(List<Map<String, Object?>>) send) =>
        CrashReporter(store: store, info: info, send: send, now: () => DateTime.utc(2026, 12, 6, 10));

    test('writes the error\'s class, the screen and the build, and nothing the person typed', () {
      final store = CrashStore(tmp())..currentScreen = '/onboarding';
      reporter(store, (r) async => const Ok<void>(null)).record('CRASH', FormatException('secret-value-123'), StackTrace.fromString('#0 f (file:///a.dart:1:1)'), where: 'zone');
      final raw = jsonEncode(store.pending().single.value.toJson());
      expect(raw, isNot(contains('secret-value-123')));
      final r = store.pending().single.value;
      expect(r.kind, 'CRASH');
      expect(r.message, 'FormatException [zone]');
      expect(r.screen, '/onboarding');
      expect(r.appVersion, '5.0.0');
      expect(r.versionCode, 100);
      expect(r.occurredAt, '2026-12-06T10:00:00.000Z');
    });

    test('sends what is kept and deletes it only when the server took it', () async {
      final store = CrashStore(tmp());
      store.record(report());
      store.record(report('CRASH'));
      var answer = const Err<void>(ApiFailure('x', status: 500));
      final sent = <int>[];
      final rep = reporter(store, (reports) async {
        sent.add(reports.length);
        return answer;
      });
      await rep.uploadPending();
      expect(store.count(), 2, reason: 'a refusal keeps the files for next time');
      answer = const Err<void>(ApiFailure('x', offline: true));
      await rep.uploadPending();
      expect(store.count(), 2);
      final ok = reporter(store, (reports) async {
        sent.add(reports.length);
        return const Ok<void>(null);
      });
      await ok.uploadPending();
      expect(store.count(), 0);
      expect(sent, [2, 2, 2]);
    });

    test('nothing kept: nothing sent', () async {
      var calls = 0;
      await reporter(CrashStore(tmp()), (r) async {
        calls++;
        return const Ok<void>(null);
      }).uploadPending();
      expect(calls, 0);
    });
  });
}
