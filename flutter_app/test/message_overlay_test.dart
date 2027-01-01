import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/chat/chat_models.dart';
import 'package:zaki_workspace/src/chat/ui/message_overlay.dart';
import 'package:zaki_workspace/src/chat/ui/message_sheet.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';

/// The message menu as the site's phone has it (`message-overlay.tsx`, `phone-menu.ts`): the bar of seven and the short menu with «المزيد», and where they stand.
Message m(Map<String, dynamic> json) => Message(json);

List<String> keys(List<MenuEntry> list) => list.map((e) => e.key).toList();

void main() {
  group('what is on offer (the site\'s registry, split as splitPhoneMenu splits it)', () {
    const dm = MessageMenuOffer(canPost: true, canModerate: false, canForward: true, canRemind: true, canMustRead: true, isDm: true);

    test('the six in the spec\'s order: رد · نسخ · تحويل · تثبيت · تعديل · حذف, on my own text in a direct chat', () {
      final e = messageMenuEntries(m(msg('a', body: 'مرحبا', mine: true)), dm);
      expect(keys(e.main), <String>['menu-reply', 'menu-copy', 'menu-forward', 'menu-pin', 'menu-edit', 'menu-delete']);
    });

    test('the rest behind «المزيد» in the site\'s order: نسخ الرابط · حدّد · ذكّرني · لازم ينقرأ', () {
      final e = messageMenuEntries(m(msg('a', body: 'مرحبا')), dm);
      expect(keys(e.more), <String>['menu-copy-link', 'menu-select', 'menu-remind', 'menu-must-read']);
    });

    test('in a group a person who does not moderate has no «تثبيت»; a moderator has it, and «ملاحظة» sits among the rest', () {
      const plain = MessageMenuOffer(canPost: true, canModerate: false, canForward: true);
      const mod = MessageMenuOffer(canPost: true, canModerate: true, canForward: true);
      expect(keys(messageMenuEntries(m(msg('a', body: 'x')), plain).main), isNot(contains('menu-pin')));
      final e = messageMenuEntries(m(msg('a', body: 'x')), mod);
      expect(keys(e.main), contains('menu-pin'));
      expect(keys(e.main), contains('menu-delete'), reason: 'a moderator may delete anybody\'s');
      expect(keys(e.more), contains('menu-note'));
    });

    test('a pinned message offers «إلغاء التثبيت» in the place of «تثبيت»', () {
      final e = messageMenuEntries(m(<String, dynamic>{...msg('a', body: 'x'), 'pinned': true}), dm);
      expect(keys(e.main), contains('menu-unpin'));
      expect(keys(e.main), isNot(contains('menu-pin')));
    });

    test('a poll and a checklist are not forwarded (a copy would carry no votes and no items)', () {
      for (final kind in <String>['POLL', 'CHECKLIST']) {
        final e = messageMenuEntries(m(<String, dynamic>{...msg('a', body: 'x'), 'kind': kind}), dm);
        expect(keys(e.main), isNot(contains('menu-forward')), reason: kind);
      }
    });

    test('a chat I may not write in: no «رد» and no «تعديل»', () {
      const closed = MessageMenuOffer(canPost: false, canModerate: false, canForward: true, isDm: true);
      final e = messageMenuEntries(m(msg('a', body: 'x', mine: true)), closed);
      expect(keys(e.main), isNot(contains('menu-reply')));
      expect(keys(e.main), isNot(contains('menu-edit')));
    });
  });

  group('the seven reactions', () {
    test('the person\'s six and a seventh that is not among them', () {
      expect(sevenReactions(quickReactions), <String>[...quickReactions, '🙏']);
      expect(sevenReactions(<String>['🙏', '👏', '😍', '💯', '🤔', '😢']), <String>['🙏', '👏', '😍', '💯', '🤔', '😢', '⭐']);
    });
  });

  group('where the bar and the menu stand (the site\'s placeOverlay)', () {
    const viewport = Size(400, 800);
    const bar = Size(282, 48);
    const menu = Size(224, 200);

    test('the bar above the message and the menu under it', () {
      final p = placeOverlay(anchor: const Rect.fromLTWH(100, 300, 150, 40), viewport: viewport, bar: bar, menu: menu, alignLeft: true);
      expect(p.bar.top, 300 - 8 - 48);
      expect(p.menu.top, 340 + 8);
    });

    test('keeps 6 from the side of the screen', () {
      final p = placeOverlay(anchor: const Rect.fromLTWH(0, 300, 100, 40), viewport: viewport, bar: bar, menu: menu, alignLeft: false);
      expect(p.menu.left, 6);
    });

    test('a message at the top of the screen: the bar stops at the edge and the menu follows under it', () {
      final p = placeOverlay(anchor: const Rect.fromLTWH(100, 10, 150, 40), viewport: viewport, bar: bar, menu: menu, alignLeft: true, insetTop: 24);
      expect(p.bar.top, 8 + 24);
      expect(p.menu.top, greaterThanOrEqualTo(p.bar.top + bar.height + 8));
    });

    test('a message at the bottom: both move up, the bar still above the menu, nothing under the edge', () {
      final p = placeOverlay(anchor: const Rect.fromLTWH(100, 740, 150, 40), viewport: viewport, bar: bar, menu: menu, alignLeft: true);
      expect(p.menu.top + menu.height, lessThanOrEqualTo(800 - 8));
      expect(p.bar.top + bar.height + 8, lessThanOrEqualTo(p.menu.top));
    });

    test('a menu with no room gets a height and scrolls', () {
      final p = placeOverlay(anchor: const Rect.fromLTWH(100, 300, 150, 40), viewport: const Size(400, 420), bar: bar, menu: const Size(224, 600), alignLeft: true);
      expect(p.menu.maxHeight, lessThan(600));
    });

    test('the panels grow from the finger when there is one (inside their own box), else from the middle of the bubble', () {
      final tap = placeOverlay(anchor: const Rect.fromLTWH(100, 300, 150, 40), viewport: viewport, bar: bar, menu: menu, alignLeft: true, tap: const Offset(130, 320));
      expect(tap.menu.originX, 130 - tap.menu.left);
      final mid = placeOverlay(anchor: const Rect.fromLTWH(100, 300, 150, 40), viewport: viewport, bar: bar, menu: menu, alignLeft: true);
      expect(mid.menu.originX, 175 - mid.menu.left);
    });

    test('the lit hole is a little larger than the bubble and never leaves the screen', () {
      final r = spotlightRect(const Rect.fromLTWH(100, 300, 150, 40), viewport)!;
      expect(r.outerRect, const Rect.fromLTWH(96, 296, 158, 48));
      expect(r.tlRadius.x, 18);
      expect(spotlightRect(const Rect.fromLTWH(0, 0, 0, 0), viewport), isNull);
      final edge = spotlightRect(const Rect.fromLTWH(0, 0, 400, 40), viewport)!;
      expect(edge.left, 0);
      expect(edge.right, lessThanOrEqualTo(400));
    });
  });

  group('on the screen', () {
    Future<({FakeApi api, FakeChatServer server})> open(WidgetTester tester, {bool oversight = false, bool canPost = true}) async {
      final api = FakeApi(signedIn: true);
      final server = FakeChatServer(api);
      server.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
      server.messages['dm1'] = <Map<String, dynamic>>[
        msg('m1', body: 'صباح الخير', at: '2026-12-12T07:00:00.000Z'),
        msg('m2', body: 'صباح النور', mine: true, status: 'read', at: '2026-12-12T07:01:00.000Z'),
      ];
      server.header('dm1', oversight: oversight, canPost: canPost);
      final r = rig(api: api);
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('dm1')));
      await tester.pumpAndSettle();
      return (api: api, server: server);
    }

    Future<void> press(WidgetTester tester, String id) async {
      await tester.longPress(find.byKey(Key('bubble-$id')));
      await tester.pumpAndSettle();
    }

    testWidgets('a long press dims the chat, lights the message, and grows the bar of seven and the short menu', (tester) async {
      await open(tester);
      await press(tester, 'm2');
      expect(find.byKey(const Key('overlay-dim')), findsOneWidget);
      for (final e in sevenReactions(quickReactions)) {
        expect(find.byKey(Key('react-$e')), findsOneWidget, reason: e);
      }
      expect(find.byKey(const Key('react-more')), findsOneWidget);
      for (final k in <String>['menu-reply', 'menu-copy', 'menu-forward', 'menu-edit', 'menu-delete', 'menu-more']) {
        expect(find.byKey(Key(k)), findsOneWidget, reason: k);
      }
      expect(find.byKey(const Key('menu-select')), findsNothing, reason: 'it is behind «المزيد»');
      // the bar is above the pressed bubble and the menu is not above the bar; both inside the screen (the newest message sits at the foot, so the menu rises over it as Telegram's does)
      final bubble = tester.getRect(find.byKey(const Key('bubble-m2')));
      final bar = tester.getRect(find.byKey(const Key('overlay-bar')));
      final menu = tester.getRect(find.byKey(const Key('overlay-menu')));
      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
      expect(bar.bottom, lessThanOrEqualTo(bubble.top));
      expect(menu.top, greaterThanOrEqualTo(bar.bottom));
      for (final r in <Rect>[bar, menu]) {
        expect(r.left, greaterThanOrEqualTo(0));
        expect(r.right, lessThanOrEqualTo(screen.width));
        expect(r.bottom, lessThanOrEqualTo(screen.height));
      }
    });

    testWidgets('«المزيد» turns the panel into the rest with «رجوع» on top and «حذف عندي» at the foot; «رجوع» brings the six back', (tester) async {
      await open(tester);
      await press(tester, 'm1');
      await tester.tap(find.byKey(const Key('menu-more')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('menu-back')), findsOneWidget);
      expect(find.byKey(const Key('menu-copy-link')), findsOneWidget);
      expect(find.byKey(const Key('menu-select')), findsOneWidget);
      expect(find.byKey(const Key('menu-hide')), findsOneWidget);
      expect(find.byKey(const Key('menu-reply')), findsNothing);
      expect(tester.getTopLeft(find.byKey(const Key('menu-back'))).dy, lessThan(tester.getTopLeft(find.byKey(const Key('menu-copy-link'))).dy));
      expect(tester.getTopLeft(find.byKey(const Key('menu-hide'))).dy, greaterThan(tester.getTopLeft(find.byKey(const Key('menu-select'))).dy));
      await tester.tap(find.byKey(const Key('menu-back')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('menu-reply')), findsOneWidget);
      expect(find.byKey(const Key('menu-more')), findsOneWidget);
    });

    testWidgets('a tap outside the panels closes it and nothing happens', (tester) async {
      final s = await open(tester);
      await press(tester, 'm1');
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('overlay-menu')), findsNothing);
      expect(s.api.calls.where((c) => c.contains('/react') || c.contains('/hide') || c.contains('/pin')), isEmpty);
    });

    testWidgets('the rows of the menu are 48 high and the panel is 224 wide, as the site\'s', (tester) async {
      await open(tester);
      await press(tester, 'm1');
      expect(tester.getSize(find.byKey(const Key('menu-reply'))).height, 48);
      expect(tester.getSize(find.byKey(const Key('overlay-menu'))).width, 224);
    });

    testWidgets('«حذف عندي» asks first; «حذف عندي» then takes the message out of MY list only', (tester) async {
      final s = await open(tester);
      await press(tester, 'm1');
      await tester.tap(find.byKey(const Key('menu-more')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu-hide')));
      await tester.pumpAndSettle();
      expect(find.text(tr('chatparity.hide.title')), findsOneWidget);
      expect(s.api.calls, isNot(contains('POST /api/chat/messages/m1/hide')), reason: 'nothing before the answer');
      await tester.tap(find.byKey(const Key('hide-confirm')));
      await tester.pumpAndSettle();
      expect(s.api.calls, contains('POST /api/chat/messages/m1/hide'));
      expect(find.byKey(const Key('bubble-m1')), findsNothing);
      expect(find.byKey(const Key('bubble-m2')), findsOneWidget, reason: 'the others are untouched');
      expect(find.text(tr('chatparity.hide.done')), findsOneWidget);
    });

    testWidgets('«حذف عندي»: «لا» leaves everything where it was', (tester) async {
      final s = await open(tester);
      await press(tester, 'm1');
      await tester.tap(find.byKey(const Key('menu-more')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu-hide')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('hide-cancel')));
      await tester.pumpAndSettle();
      expect(s.api.calls, isNot(contains('POST /api/chat/messages/m1/hide')));
      expect(find.byKey(const Key('bubble-m1')), findsOneWidget);
    });

    testWidgets('the owner reading in silent oversight gets no menu at all', (tester) async {
      await open(tester, oversight: true);
      await press(tester, 'm1');
      expect(find.byKey(const Key('overlay-dim')), findsNothing);
      expect(find.byKey(const Key('menu-reply')), findsNothing);
    });

    testWidgets('with the system\'s «remove animations» the panels are simply there', (tester) async {
      await open(tester);
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await tester.longPress(find.byKey(const Key('bubble-m1')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      expect(find.byKey(const Key('menu-reply')), findsOneWidget);
    });
  });
}
