import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/shots.dart';
import 'support/tour.dart';

/// THE MESSAGE MENU WITH WHAT THE SITE HAS (the audit of 2026-12-16): «نسخ الرابط», «ذكّرني» and «لازم ينقرأ» beside reply, copy, pin, forward…
void main() {
  for (final theme in <String>['night', 'tg-day']) {
    group('[$theme]', () {
      screenTest('the message menu', (tester) async {
        final t = await openTour(tester, theme: theme);
        (t.chat.headers['dm1']!['me'] as Map<String, dynamic>)
          ..['canRemind'] = true
          ..['canMustRead'] = true;
        await t.push(tester, '/chat/dm1');
        await tester.longPress(find.byKey(const Key('bubble-m09')));
        await tester.pumpAndSettle();
        await shot(tester, 'phone/$theme/message_menu');
      });
    });
  }
}
