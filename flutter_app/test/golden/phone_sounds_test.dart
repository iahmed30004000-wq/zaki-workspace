import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/net/models.dart';

import 'support/shots.dart';
import 'support/tour.dart';

/// «الإشعارات والأصوات» OF «حسابي», AS A PICTURE: the switch, the six message tones, the volume and «جرّب الصوت» (the site's «الإعدادات ← الإشعارات»).
void main() {
  for (final theme in <String>['night', 'tg-day']) {
    group('[$theme]', () {
      screenTest('the message tones in «حسابي»', (tester) async {
        final t = await openTour(tester, theme: theme);
        t.api.meNow = const Me(id: 'u1', name: 'أحمد', username: 'ahmad', chatSounds: true);
        await t.go(tester, '/account');
        await tester.scrollUntilVisible(find.byKey(const Key('chat-sound-try')), 300, scrollable: find.byType(Scrollable).first);
        await tester.pumpAndSettle();
        await shot(tester, 'phone/$theme/sounds_settings');
      });
    });
  }
}
