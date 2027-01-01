import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/shots.dart';
import 'support/tour.dart';

/// A MESSAGE HALF-WAY THROUGH THE SWIPE TO REPLY, AS A PICTURE: the bubble follows the finger and the arrow it uncovers grows (the site's `swipe-reply.ts`).
void main() {
  for (final theme in <String>['night', 'tg-day']) {
    group('[$theme]', () {
      screenTest('a message being swiped', (tester) async {
        final t = await openTour(tester, theme: theme);
        await t.push(tester, '/chat/dm1');
        final g = await tester.startGesture(tester.getCenter(find.byKey(const Key('bubble-m09'))));
        await g.moveBy(const Offset(-20, 0));
        await g.moveBy(const Offset(-28, 0));
        await tester.pump();
        await shot(tester, 'phone/$theme/swipe_reply');
        await g.up();
        await tester.pumpAndSettle();
      });
    });
  }
}
