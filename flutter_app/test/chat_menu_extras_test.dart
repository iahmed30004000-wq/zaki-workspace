import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';
import 'support/work_fixtures.dart';

/// The site's message menu has more than the phone had (the audit of 2026-12-16): «نسخ الرابط», «ذكّرني» and «لازم ينقرأ».
Future<({FakeApi api, FakeWorkServer work})> open(WidgetTester tester, {bool canRemind = false, bool canMustRead = false, bool canModerate = false, bool mineWithPreview = false, bool more = true}) async {
  final api = FakeApi(signedIn: true);
  final server = FakeChatServer(api);
  server.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  server.messages['dm1'] = <Map<String, dynamic>>[
    mineWithPreview ? <String, dynamic>{...msg('m1', body: 'شوفي https://example.com', mine: true, at: '2026-12-12T07:00:00.000Z'), 'preview': <String, dynamic>{'url': 'https://example.com', 'title': 'مثال'}} : msg('m1', body: 'جهّزي العرض قبل الغد', at: '2026-12-12T07:00:00.000Z'),
  ];
  server.header('dm1', canModerate: canModerate);
  (server.headers['dm1']!['me'] as Map<String, dynamic>)
    ..['canRemind'] = canRemind
    ..['canMustRead'] = canMustRead;
  final work = FakeWorkServer(api);
  final r = rig(api: api);
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey<String>('dm1')));
  await tester.pumpAndSettle();
  await tester.longPress(find.byKey(const Key('bubble-m1')));
  await tester.pumpAndSettle();
  // the site's phone menu: the six on top, the rest behind «المزيد»
  if (more) {
    await tester.tap(find.byKey(const Key('menu-more')));
    await tester.pumpAndSettle();
  }
  return (api: api, work: work);
}

void main() {
  group('the message menu: what the site has and the phone lacked', () {
    testWidgets('«نسخ الرابط» puts the site\'s address of the message on the clipboard', (tester) async {
      String? clip;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') clip = (call.arguments as Map)['text'] as String?;
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await open(tester);
      await tester.tap(find.byKey(const Key('menu-copy-link')));
      await tester.pumpAndSettle();
      expect(clip, 'https://workspace.zakiai.io/chat/dm1?m=m1');
      expect(find.text(tr('chatc.menu.copied')), findsOneWidget);
    });

    testWidgets('«ذكّرني» and «لازم ينقرأ» appear only where the site says the person may', (tester) async {
      await open(tester);
      expect(find.byKey(const Key('menu-remind')), findsNothing);
      expect(find.byKey(const Key('menu-must-read')), findsNothing);
    });

    testWidgets('«ذكّرني»: a quick moment is saved on the message through the site\'s reminders door', (tester) async {
      final s = await open(tester, canRemind: true);
      await tester.tap(find.byKey(const Key('menu-remind')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('remind-0')));
      await tester.pumpAndSettle();
      final sent = s.work.wrote('POST', '/api/reminders').single.body! as Map;
      expect(sent['messageId'], 'm1');
      expect(sent['title'], 'جهّزي العرض قبل الغد');
      expect(sent['dueAt'], isA<String>());
      expect(find.text(tr('reminder.saved')), findsOneWidget);
    });

    testWidgets('«لازم ينقرأ»: marks the message, and the menu then offers the way back', (tester) async {
      final s = await open(tester, canMustRead: true);
      expect(find.descendant(of: find.byKey(const Key('menu-must-read')), matching: find.text(tr('mustread.menu.on'))), findsOneWidget);
      await tester.tap(find.byKey(const Key('menu-must-read')));
      await tester.pumpAndSettle();
      expect(s.api.calls, contains('POST /api/chat/messages/m1/must-read'));
      expect(find.text(tr('mustread.badge')), findsWidgets);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      await tester.longPress(find.byKey(const Key('bubble-m1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu-more')));
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byKey(const Key('menu-must-read')), matching: find.text(tr('mustread.menu.off'))), findsOneWidget);
    });

    testWidgets('«ملاحظة للمشرفين» is not offered to somebody who does not moderate', (tester) async {
      await open(tester);
      expect(find.byKey(const Key('menu-note')), findsNothing);
    });

    testWidgets('«ملاحظة للمشرفين»: a moderator writes the line, it goes to the site and is confirmed', (tester) async {
      final s = await open(tester, canModerate: true);
      await tester.tap(find.byKey(const Key('menu-note')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('ask-text')), 'تابعوها');
      await tester.tap(find.byKey(const Key('ask-ok')));
      await tester.pumpAndSettle();
      expect(s.api.calls, contains('POST /api/chat/messages/m1/notes'));
      expect(find.text(tr('chatc.menu.note_saved')), findsOneWidget);
    });

    testWidgets('«شيل المعاينة»: my own message with a link card has it; the card goes', (tester) async {
      final s = await open(tester, mineWithPreview: true);
      await tester.tap(find.byKey(const Key('menu-remove-preview')));
      await tester.pumpAndSettle();
      expect(s.api.calls, contains('DELETE /api/chat/messages/m1/preview'));
      expect(find.text(tr('chatlp.removed')), findsOneWidget);
    });
  });
}
