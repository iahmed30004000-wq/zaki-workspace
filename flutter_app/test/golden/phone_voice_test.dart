import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:material_ui/material_ui.dart';

import 'support/shots.dart';
import 'support/tour.dart';

/// THE PHONE'S MIC, AS PICTURES (the audit of 2026-12-16 22:15): a tap starts a locked take with its bin, its pause and its send, as the site's mobile composer does.
void main() {
  for (final theme in <String>['night', 'tg-day']) {
    group('[$theme]', () {
      screenTest('the voice take: locked, recording', (tester) async {
        final t = await openTour(tester, theme: theme);
        await t.push(tester, '/chat/dm1');
        await tester.tap(find.byKey(const Key('composer-mic')));
        await tester.pump(const Duration(milliseconds: 300));
        for (final l in const <int>[10, 35, 70, 90, 55, 20, 60, 85, 40, 15, 50, 75, 95, 30, 65]) {
          t.recorder.hear(l);
        }
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.byKey(const Key('rec-send')), findsOneWidget);
        await shot(tester, 'phone/$theme/voice_locked');
      });

      screenTest('the voice take: held, with the wave and the lock above the mic', (tester) async {
        final t = await openTour(tester, theme: theme);
        await t.push(tester, '/chat/dm1');
        final g = await tester.startGesture(tester.getCenter(find.byKey(const Key('composer-mic'))));
        await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
        for (final l in const <int>[10, 35, 70, 90, 55, 20, 60, 85, 40, 15, 50, 75, 95, 30]) {
          t.recorder.hear(l);
        }
        await tester.pump(const Duration(milliseconds: 250));
        await shot(tester, 'phone/$theme/voice_held');
        await g.up();
        await tester.pump();
      });

      screenTest('the voice take: paused', (tester) async {
        final t = await openTour(tester, theme: theme);
        await t.push(tester, '/chat/dm1');
        await tester.tap(find.byKey(const Key('composer-mic')));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.byKey(const Key('rec-pause')));
        await tester.pump(const Duration(milliseconds: 300));
        await shot(tester, 'phone/$theme/voice_paused');
      });
    });
  }
}
