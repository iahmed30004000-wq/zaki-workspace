import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The microphone, the way Android wants it (Ahmad's order of 2026-12-16 22:17): the permission is declared in the manifest, and it is asked for at the
/// moment of use — by the recorder's own start, never at the app's start.
void main() {
  test('the Android manifest declares RECORD_AUDIO', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, contains('android.permission.RECORD_AUDIO'));
  });

  test('the recorder asks for the permission when a take is started, and says «granted» when only the window was answered', () {
    final real = File('lib/src/chat/platform_real.dart').readAsStringSync();
    final start = real.substring(real.indexOf('Future<RecordStart> _piece()'), real.indexOf('Future<RecordStart> start()'));
    expect(start, contains('hasPermission(request: false)'), reason: 'ask quietly first');
    expect(start, contains('await r.hasPermission()'), reason: 'then the system\'s window, at the moment of use');
    expect(start, contains('RecordStart.granted'));
    expect(start, contains('RecordStart.denied'));
  });

  test('nothing asks for the microphone when the app starts', () {
    for (final f in <String>['lib/main.dart', 'lib/src/bootstrap.dart']) {
      if (!File(f).existsSync()) continue;
      expect(File(f).readAsStringSync(), isNot(contains('hasPermission')), reason: f);
    }
  });
}
