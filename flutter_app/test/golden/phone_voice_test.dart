import 'package:flutter_test/flutter_test.dart';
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
        expect(find.byKey(const Key('rec-send')), findsOneWidget);
        await shot(tester, 'phone/$theme/voice_locked');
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
