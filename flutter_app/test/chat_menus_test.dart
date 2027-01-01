import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/chat/chat_models.dart';
import 'package:zaki_workspace/src/chat/merge.dart';
import 'package:zaki_workspace/src/chat/ui/forward_sheet.dart';
import 'package:zaki_workspace/src/chat/ui/conversation_header.dart' show HeadStrip;
import 'package:zaki_workspace/src/chat/ui/message_overlay.dart' show sevenReactions;
import 'package:zaki_workspace/src/chat/ui/message_sheet.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart' show failureOf;
import 'package:zaki_workspace/src/theme/glass.dart';
import 'package:zaki_workspace/src/theme/palettes.g.dart';

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';

class Screen {
  Screen(this.api, this.server, this.r);
  final FakeApi api;
  final FakeChatServer server;
  final Rig r;
}

Future<Screen> openChat(WidgetTester tester, {List<Map<String, dynamic>>? messages, void Function(FakeChatServer s)? setUp, bool canModerate = false}) async {
  final api = FakeApi(signedIn: true);
  final server = FakeChatServer(api);
  server.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  server.messages['dm1'] = messages ??
      <Map<String, dynamic>>[
        msg('m1', body: 'صباح الخير', at: '2026-12-12T07:00:00.000Z'),
        msg('m2', body: 'صباح النور', mine: true, status: 'read', at: '2026-12-12T07:01:00.000Z'),
        msg('m3', body: 'كيفك؟', at: '2026-12-12T08:00:00.000Z'),
      ];
  server.header('dm1', canModerate: canModerate);
  setUp?.call(server);
  final r = rig(api: api);
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey<String>('dm1')));
  await tester.pumpAndSettle();
  return Screen(api, server, r);
}

Future<void> openMenu(WidgetTester tester, String id) async {
  await tester.longPress(find.byKey(Key('bubble-$id')));
  await tester.pumpAndSettle();
}

/// «المزيد»: the rest of the site's list (حدّد, نسخ الرابط…) is behind it, as on the site's phone.
Future<void> openMore(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('menu-more')));
  await tester.pumpAndSettle();
}

String? chip(WidgetTester tester, String emoji) {
  final f = find.byKey(Key('reaction-$emoji'));
  if (f.evaluate().isEmpty) return null;
  return tester.widget<Text>(find.descendant(of: f, matching: find.byType(Text)).first).data;
}

/// The colour the icon of the button [key] is drawn in.
Color? iconColour(WidgetTester tester, String key) => tester.widget<Icon>(find.descendant(of: find.byKey(Key(key)), matching: find.byType(Icon))).color;

void main() {
  cardTests();
  group('reactions', () {
    test('toggling: a new emoji is added with me in it, mine again takes it away, somebody else\'s counts me in', () {
      final base = <Reaction>[const Reaction(<String, dynamic>{'emoji': '👍', 'count': 2, 'mine': false}), const Reaction(<String, dynamic>{'emoji': '❤️', 'count': 1, 'mine': true})];
      final added = reactionsToggled(base, '🔥');
      expect(added.map((r) => r['emoji']), <String>['👍', '❤️', '🔥']);
      expect(added.last, <String, dynamic>{'emoji': '🔥', 'count': 1, 'mine': true});
      final joined = reactionsToggled(base, '👍');
      expect(joined.first, <String, dynamic>{'emoji': '👍', 'count': 3, 'mine': true});
      final gone = reactionsToggled(base, '❤️');
      expect(gone.map((r) => r['emoji']), <String>['👍'], reason: 'my only reaction of that emoji: the chip goes');
      expect(base.last.count, 1, reason: 'the input is never changed');
    });

    testWidgets('the menu has the site\'s six reactions; one tap draws the chip at once and tells the site; the chip again takes it back', (tester) async {
      final s = await openChat(tester);
      await openMenu(tester, 'm1');
      for (final e in quickReactions) {
        expect(find.byKey(Key('react-$e')), findsOneWidget);
      }
      await tester.tap(find.byKey(const Key('react-🔥')));
      await tester.pumpAndSettle();
      expect(s.api.calls, contains('POST /api/chat/messages/m1/react'));
      expect((s.server.told['POST /api/chat/messages/m1/react'] as Map)['emoji'], '🔥');
      expect(chip(tester, '🔥'), '🔥 1');
      await tester.tap(find.byKey(const Key('reaction-🔥')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reaction-🔥')), findsNothing, reason: 'my only reaction: the chip leaves');
      expect(s.api.calls.where((c) => c == 'POST /api/chat/messages/m1/react'), hasLength(2));
    });

    testWidgets('on a phone 320 wide the seven reactions and «⌄» fit the bar: nothing overflows, each stands whole inside the screen', (tester) async {
      await openChat(tester);
      tester.view.physicalSize = const Size(640, 1600);
      await tester.pumpAndSettle();
      await openMenu(tester, 'm1');
      expect(tester.takeException(), isNull, reason: 'the row spilled');
      final keys = <String>[...sevenReactions(quickReactions).map((e) => 'react-$e'), 'react-more'];
      Rect? prev;
      for (final k in keys) {
        final r = tester.getRect(find.byKey(Key(k)));
        // in Arabic the first reaction stands at the right and each next one to its left, none over another
        if (prev != null) expect(r.right, lessThanOrEqualTo(prev.left + 0.5), reason: '$k does not overlap the one before it');
        prev = r;
        expect(r.left, greaterThanOrEqualTo(0), reason: k);
        expect(r.right, lessThanOrEqualTo(320), reason: k);
        expect(r.width, greaterThanOrEqualTo(30), reason: '$k stays a target of at least 30 (the site\'s are 38 where there is room)');
      }
    });

    testWidgets('a reaction the site refuses is drawn back to what it was, and the person is told', (tester) async {
      final s = await openChat(tester, setUp: (s) => s.reactRefused = true);
      await openMenu(tester, 'm1');
      await tester.tap(find.byKey(const Key('react-👍')));
      await tester.pumpAndSettle();
      expect(s.api.calls, contains('POST /api/chat/messages/m1/react'));
      expect(find.byKey(const Key('reaction-👍')), findsNothing);
      expect(find.text(tr('chatc.menu.failed')), findsOneWidget);
    });

    testWidgets('«+» opens the emoji picker alone (no stickers, no GIFs) and a pick is the reaction', (tester) async {
      final s = await openChat(tester);
      await openMenu(tester, 'm3');
      await tester.tap(find.byKey(const Key('react-more')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('emoji-tab-1')), findsNothing);
      await tester.tap(find.byKey(const Key('emoji-😀')));
      await tester.pumpAndSettle();
      expect((s.server.told['POST /api/chat/messages/m3/react'] as Map)['emoji'], '😀');
      expect(chip(tester, '😀'), '😀 1');
    });

    testWidgets('a chat I may not write in keeps the site\'s bar (the server decides a reaction) but has no «رد» and no «تعديل»', (tester) async {
      await openChat(tester, setUp: (s) => s.header('dm1', canPost: false));
      await openMenu(tester, 'm1');
      expect(find.byKey(const Key('react-👍')), findsOneWidget);
      expect(find.byKey(const Key('menu-reply')), findsNothing);
      expect(find.byKey(const Key('menu-edit')), findsNothing);
    });
  });

  group('pins', () {
    testWidgets('pinning from the menu: the site is told, the bubble carries the pin and the bar on top shows the message', (tester) async {
      final s = await openChat(tester);
      expect(find.byKey(const Key('pin-bar')), findsNothing);
      await openMenu(tester, 'm1');
      await tester.tap(find.byKey(const Key('menu-pin')));
      await tester.pumpAndSettle();
      expect(s.api.calls, contains('POST /api/chat/messages/m1/pin'));
      expect(find.byKey(const Key('pinned-mark')), findsOneWidget);
      expect(find.byKey(const Key('pin-bar')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('pin-bar')), matching: find.text('صباح الخير')), findsOneWidget);
      // the menu now offers the way back
      await openMenu(tester, 'm1');
      expect(find.byKey(const Key('menu-pin')), findsNothing);
      await tester.tap(find.byKey(const Key('menu-unpin')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('pin-bar')), findsNothing);
      expect(find.byKey(const Key('pinned-mark')), findsNothing);
    });

    testWidgets('a refused pin changes nothing and says so', (tester) async {
      await openChat(tester, setUp: (s) => s.pinRefused = true);
      await openMenu(tester, 'm1');
      await tester.tap(find.byKey(const Key('menu-pin')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('pin-bar')), findsNothing);
      expect(find.text(tr('chatc.menu.failed')), findsOneWidget);
    });

    testWidgets('two pins: the bar says which, a tap moves to the next; «إلغاء تثبيت الكل» asks first and clears them all', (tester) async {
      final s = await openChat(tester, setUp: (s) {
        s.messages['dm1']![0] = <String, dynamic>{...s.messages['dm1']![0], 'pinned': true};
        s.messages['dm1']![2] = <String, dynamic>{...s.messages['dm1']![2], 'pinned': true};
        s.header('dm1');
        s.headers['dm1']!['pinnedMessages'] = <Object>[
          <String, dynamic>{'id': 'm3', 'authorName': 'سارة', 'preview': 'كيفك؟'},
          <String, dynamic>{'id': 'm1', 'authorName': 'سارة', 'preview': 'صباح الخير'},
        ];
      });
      final bar = find.byKey(const Key('pin-bar'));
      expect(find.descendant(of: bar, matching: find.text('كيفك؟')), findsOneWidget, reason: 'the newest pin first');
      expect(find.descendant(of: bar, matching: find.text(tr('chatc.pinbar.numbered', {'n': 2}))), findsOneWidget);
      await tester.tap(bar);
      await tester.pumpAndSettle();
      expect(find.descendant(of: bar, matching: find.text('صباح الخير')), findsOneWidget, reason: 'the second tap shows the next pinned message');
      await tester.tap(find.byKey(const Key('pin-bar-menu')));
      await tester.pumpAndSettle();
      expect(find.text(tr('chatc.pinbar.unpin_all_confirm', {'n': 2})), findsOneWidget);
      await tester.tap(find.byKey(const Key('unpin-cancel')));
      await tester.pumpAndSettle();
      expect(s.api.calls.where((c) => c.startsWith('DELETE /api/chat/conversations/dm1/pins')), isEmpty);
      await tester.tap(find.byKey(const Key('pin-bar-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('unpin-confirm')));
      await tester.pumpAndSettle();
      expect(s.api.calls, contains('DELETE /api/chat/conversations/dm1/pins'));
      expect(find.byKey(const Key('pin-bar')), findsNothing);
    });
  });

  group('jumping to a message', () {
    List<Map<String, dynamic>> longChat() => <Map<String, dynamic>>[
          for (var i = 1; i <= 120; i++) msg('m$i', body: 'رسالة رقم $i', at: '2026-12-10T${(i ~/ 60 + 8).toString().padLeft(2, '0')}:${(i % 60).toString().padLeft(2, '0')}:00.000Z', extra: i == 119 ? <String, dynamic>{'replyTo': <String, dynamic>{'id': 'm5', 'authorName': 'سارة', 'preview': 'رسالة رقم 5'}} : null),
        ];

    testWidgets('tapping the quote of a reply to an OLD message opens the window around it, shows it, and «إلى الأحدث» comes back', (tester) async {
      final s = await openChat(tester, messages: longChat());
      expect(find.byKey(const Key('bubble-m5')), findsNothing, reason: 'the phone holds only the newest page');
      await tester.tap(find.byKey(const Key('reply-block')));
      await tester.pumpAndSettle();
      expect(s.api.calls.any((c) => c.startsWith('GET /api/chat/conversations/dm1/messages')), isTrue);
      expect(s.server.lastQuery['around'], 'm5');
      expect(find.byKey(const Key('bubble-m5')), findsOneWidget);
      expect(find.byKey(const Key('to-newest')), findsOneWidget, reason: 'the window is not at the newest messages any more');
      await tester.tap(find.byKey(const Key('to-newest')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('bubble-m120')), findsOneWidget);
      expect(find.byKey(const Key('bubble-m5')), findsNothing);
    });

    testWidgets('a quote whose original the site no longer gives says so and stays where it is', (tester) async {
      final msgs = longChat();
      msgs[118] = <String, dynamic>{...msgs[118], 'replyTo': <String, dynamic>{'id': 'gone', 'authorName': 'سارة', 'preview': 'x'}};
      await openChat(tester, messages: msgs);
      await tester.tap(find.byKey(const Key('reply-block')));
      await tester.pumpAndSettle();
      expect(find.text(tr('chatfwd.source_gone')), findsOneWidget);
      expect(find.byKey(const Key('bubble-m120')), findsOneWidget);
    });
  });

  group('forward', () {
    Map<String, dynamic> targets({bool saved = true}) => <String, dynamic>{
          'saved': saved ? <String, dynamic>{'id': null} : null,
          'targets': <Object>[
            <String, dynamic>{'id': 'dm2', 'kind': 'DM', 'title': 'خالد', 'emoji': null, 'avatarUrl': null, 'spaceId': null, 'spaceName': null, 'lastAt': '2026-12-12T08:00:00.000Z'},
            <String, dynamic>{'id': 'g1', 'kind': 'GROUP', 'title': 'فريق المبيعات', 'emoji': null, 'avatarUrl': null, 'spaceId': null, 'spaceName': null, 'lastAt': '2026-12-11T08:00:00.000Z'},
            <String, dynamic>{'id': 't1', 'kind': 'TOPIC', 'title': 'إعلانات', 'emoji': null, 'avatarUrl': null, 'spaceId': 's1', 'spaceName': 'المبيعات', 'lastAt': '2026-12-10T08:00:00.000Z'},
          ],
          'recents': <Object>['g1'],
        };

    testWidgets('forwarding one message: pick two places, hide the author, add a comment; the site gets exactly that, and the person is told', (tester) async {
      final s = await openChat(tester, setUp: (s) => s.forwardTargets = targets());
      await openMenu(tester, 'm1');
      await tester.tap(find.byKey(const Key('menu-forward')));
      await tester.pumpAndSettle();
      expect(find.text(tr('chatfwd.title.one')), findsOneWidget);
      // the recent one first, then the rest; my saved chat on top
      final order = <String>['forward-saved', 'forward-g1', 'forward-dm2', 'forward-t1'];
      final tops = <double>[for (final k in order) tester.getTopLeft(find.byKey(Key(k))).dy];
      expect(tops, orderedEquals(<double>[...tops]..sort()));
      await tester.tap(find.byKey(const Key('forward-g1')));
      await tester.tap(find.byKey(const Key('forward-dm2')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('forward-comment')), 'شوف هاي');
      await tester.tap(find.byKey(const Key('forward-hide-author')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('forward-send')));
      await tester.pumpAndSettle();
      final sent = s.server.told['POST /api/chat/messages/forward'] as Map<String, Object?>;
      expect(sent['messageIds'], <String>['m1']);
      expect(sent['targetIds'], <String>['g1', 'dm2']);
      expect(sent['withoutAuthor'], true);
      expect(sent['comment'], 'شوف هاي');
      expect(find.text(tr('chatfwd.done_all')), findsOneWidget);
    });

    testWidgets('a place that refuses is counted: «تحوّلت لـ 1 من 2», and my saved chat is made first when it has no id yet', (tester) async {
      final s = await openChat(tester, setUp: (s) {
        s.forwardTargets = targets();
        s.forwardRefused.add('dm2');
      });
      await openMenu(tester, 'm2');
      await tester.tap(find.byKey(const Key('menu-forward')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('forward-dm2')));
      await tester.tap(find.byKey(const Key('forward-saved')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('forward-send')));
      await tester.pumpAndSettle();
      expect((s.server.told['POST /api/chat/dm'] as Map)['saved'], true);
      expect((s.server.told['POST /api/chat/messages/forward'] as Map)['targetIds'], <String>['dm2', 'saved1']);
      expect(find.text(tr('chatfwd.done_some', {'ok': 1, 'total': 2})), findsOneWidget);
    });

    testWidgets('at most ten places; the eleventh is refused with the site\'s sentence', (tester) async {
      final s = await openChat(tester, setUp: (s) {
        s.forwardTargets = <String, dynamic>{
          'saved': null,
          'targets': <Object>[for (var i = 0; i < 12; i++) <String, dynamic>{'id': 'c$i', 'kind': 'GROUP', 'title': 'مجموعة $i', 'lastAt': '2026-12-10T08:00:00.000Z'}],
          'recents': <Object>[],
        };
      });
      await openMenu(tester, 'm1');
      await tester.tap(find.byKey(const Key('menu-forward')));
      await tester.pumpAndSettle();
      final list = find.descendant(of: find.byType(ForwardSheet), matching: find.byType(Scrollable)).first;
      Future<void> pick(int i) async {
        await tester.scrollUntilVisible(find.byKey(Key('forward-c$i')), 120, scrollable: list);
        await tester.tap(find.byKey(Key('forward-c$i')));
        await tester.pumpAndSettle();
      }

      for (var i = 0; i < 10; i++) {
        await pick(i);
      }
      expect(find.text(tr('chatfwd.max')), findsNothing);
      await pick(10);
      expect(find.text(tr('chatfwd.max')), findsOneWidget);
      // said INSIDE the sheet: a toast of the page stands under a sheet that covers most of the screen, where nobody sees it
      expect(find.descendant(of: find.byType(ForwardSheet), matching: find.byKey(const Key('forward-max'))), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing, reason: 'no toast under the sheet');
      // and it goes when a pick is taken back
      await tester.tap(find.byKey(const Key('forward-c9')));
      await tester.pumpAndSettle();
      expect(find.text(tr('chatfwd.max')), findsNothing);
      await pick(10);
      expect(find.text(tr('chatfwd.max')), findsNothing, reason: 'the room freed by the taken-back pick is used by this one');
      await tester.tap(find.byKey(const Key('forward-send')));
      await tester.pumpAndSettle();
      expect(((s.server.told['POST /api/chat/messages/forward'] as Map)['targetIds'] as List), <String>[for (var i = 0; i < 9; i++) 'c$i', 'c10']);
    });

    testWidgets('the sheet cannot load its list: it says so and retrying loads it', (tester) async {
      final s = await openChat(tester);
      await openMenu(tester, 'm1');
      await tester.tap(find.byKey(const Key('menu-forward')));
      await tester.pumpAndSettle();
      expect(find.text(tr('chatfwd.load_failed')), findsOneWidget);
      s.server.forwardTargets = targets(saved: false);
      await tester.tap(find.byKey(const Key('forward-retry')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('forward-dm2')), findsOneWidget);
      expect(find.byKey(const Key('forward-saved')), findsNothing, reason: 'the company has no saved chat');
    });

    testWidgets('searching narrows by name', (tester) async {
      await openChat(tester, setUp: (s) => s.forwardTargets = targets());
      await openMenu(tester, 'm1');
      await tester.tap(find.byKey(const Key('menu-forward')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('forward-search')), 'خالد');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('forward-dm2')), findsOneWidget);
      expect(find.byKey(const Key('forward-g1')), findsNothing);
      await tester.enterText(find.byKey(const Key('forward-search')), 'ما في هيك');
      await tester.pumpAndSettle();
      expect(find.text(tr('chatfwd.none')), findsOneWidget);
    });
  });

  group('selection', () {
    testWidgets('«حدّد» turns the screen into selection mode: a tick per message, a counter, and the composer steps aside; the close button leaves it', (tester) async {
      await openChat(tester);
      await openMenu(tester, 'm1');
      await openMore(tester);
      await tester.tap(find.byKey(const Key('menu-select')));
      await tester.pumpAndSettle();
      expect(find.text(trPlural('chatsel.bar.count', 1)), findsOneWidget);
      expect(find.byKey(const Key('selected-m1')), findsOneWidget);
      expect(find.byKey(const Key('unselected-m3')), findsOneWidget);
      expect(find.byKey(const Key('composer-field')), findsNothing);
      // the selection's head is in the glass header's place, never a bar: the way out in round glass, the count in a glass pill, forward, copy
      // and delete in one glass pill — in the glass's text colour (the danger colour on glass is under 3:1 in five themes)
      expect(find.byType(AppBar), findsNothing);
      expect(tester.widget(find.byKey(const Key('sel-close'))), isA<PillIcon>());
      expect(find.descendant(of: find.byKey(const Key('sel-count-pill')), matching: find.text(trPlural('chatsel.bar.count', 1))), findsOneWidget);
      final c = themeOf(defaultThemeKey).colors;
      for (final key in <String>['sel-forward', 'sel-copy', 'sel-delete']) {
        expect(find.ancestor(of: find.byKey(Key(key)), matching: find.byType(HeadStrip)), findsOneWidget, reason: '$key on the strip');
      }
      expect(iconColour(tester, 'sel-forward'), c.fg);
      expect(iconColour(tester, 'sel-copy'), c.fg);
      expect(iconColour(tester, 'sel-delete'), c.fgMuted, reason: 'somebody else\'s message cannot be deleted: quiet');
      await tester.tap(find.byKey(const Key('select-m3')));
      await tester.pumpAndSettle();
      expect(find.text(trPlural('chatsel.bar.count', 2)), findsOneWidget);
      await tester.tap(find.byKey(const Key('select-m3')));
      await tester.pumpAndSettle();
      expect(find.text(trPlural('chatsel.bar.count', 1)), findsOneWidget);
      await tester.tap(find.byKey(const Key('sel-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('composer-field')), findsOneWidget);
      expect(find.byKey(const Key('selected-m1')), findsNothing);
    });

    testWidgets('while messages are picked, how many names the page and is heard as a heading, as Material\'s bar did', (tester) async {
      final semantics = tester.ensureSemantics();
      await openChat(tester);
      await openMenu(tester, 'm1');
      await openMore(tester);
      await tester.tap(find.byKey(const Key('menu-select')));
      await tester.pumpAndSettle();
      expect(tester.getSemantics(find.byKey(const Key('sel-count'))), isSemantics(isHeader: true, namesRoute: true, label: trPlural('chatsel.bar.count', 1)));
      semantics.dispose();
    });

    testWidgets('forwarding is an arrow that points ahead in Arabic: it turns with the reading direction, in the menu and in the selection\'s head', (tester) async {
      await openChat(tester);
      await openMenu(tester, 'm1');
      IconData iconOf(String key) => tester.widget<Icon>(find.descendant(of: find.byKey(Key(key)), matching: find.byType(Icon))).icon!;
      expect(iconOf('menu-forward').matchTextDirection, isTrue, reason: 'the message\'s menu');
      await openMore(tester);
      await tester.tap(find.byKey(const Key('menu-select')));
      await tester.pumpAndSettle();
      expect(iconOf('sel-forward').matchTextDirection, isTrue, reason: 'the selection\'s head');
    });

    testWidgets('copy puts the ticked messages on the clipboard, oldest first, each with who and when', (tester) async {
      String? clip;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') clip = (call.arguments as Map)['text'] as String;
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await openChat(tester);
      await openMenu(tester, 'm3');
      await openMore(tester);
      await tester.tap(find.byKey(const Key('menu-select')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('select-m1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sel-copy')));
      await tester.pumpAndSettle();
      expect(clip, isNotNull);
      expect(clip!.indexOf('صباح الخير'), lessThan(clip!.indexOf('كيفك؟')), reason: 'written order, not tick order');
      expect(clip, contains('سارة'));
      expect(find.text(tr('chatsel.copied')), findsOneWidget);
      expect(find.byKey(const Key('sel-close')), findsNothing, reason: 'copying ends the selection');
    });

    testWidgets('forwarding a selection sends every ticked id once', (tester) async {
      final s = await openChat(tester, setUp: (s) => s.forwardTargets = <String, dynamic>{
            'saved': null,
            'targets': <Object>[<String, dynamic>{'id': 'dm2', 'kind': 'DM', 'title': 'خالد'}],
            'recents': <Object>[],
          });
      await openMenu(tester, 'm1');
      await openMore(tester);
      await tester.tap(find.byKey(const Key('menu-select')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('select-m2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sel-forward')));
      await tester.pumpAndSettle();
      expect(find.text(tr('chatfwd.title.two')), findsOneWidget);
      await tester.tap(find.byKey(const Key('forward-dm2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('forward-send')));
      await tester.pumpAndSettle();
      expect((s.server.told['POST /api/chat/messages/forward'] as Map)['messageIds'], <String>['m1', 'm2']);
      expect(find.byKey(const Key('sel-close')), findsNothing);
    });

    testWidgets('deleting a selection asks first, deletes only what is mine, and says «انحذفت 1 من 2»', (tester) async {
      final s = await openChat(tester);
      await openMenu(tester, 'm2');
      await openMore(tester);
      await tester.tap(find.byKey(const Key('menu-select')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('select-m1')));
      await tester.pumpAndSettle();
      // in the glass's text colour, not the danger colour: on glass the danger colour is under 3:1 in five themes (the dialog that follows says
      // what will go)
      expect(iconColour(tester, 'sel-delete'), themeOf(defaultThemeKey).colors.fg);
      await tester.tap(find.byKey(const Key('sel-delete')));
      await tester.pumpAndSettle();
      expect(find.text(tr('chatsel.del.title')), findsOneWidget);
      expect(find.text(tr('chatsel.del.some_yours', {'ok': 1, 'total': 2})), findsOneWidget, reason: 'the person is told before that only one of the two is theirs');
      await tester.tap(find.byKey(const Key('delete-cancel')));
      await tester.pumpAndSettle();
      expect(s.api.calls.where((c) => c == 'POST /api/chat/messages/delete'), isEmpty);
      await tester.tap(find.byKey(const Key('sel-delete')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('delete-confirm')));
      await tester.pumpAndSettle();
      expect((s.server.told['POST /api/chat/messages/delete'] as Map)['ids'], <String>['m2'], reason: 'somebody else\'s message is never even asked for');
      expect(find.textContaining(tr('chatc.deleted'), findRichText: true), findsOneWidget);
      expect(find.textContaining('صباح الخير', findRichText: true), findsOneWidget);
    });

    testWidgets('the system back button leaves selection mode first, not the conversation', (tester) async {
      await openChat(tester);
      await openMenu(tester, 'm1');
      await openMore(tester);
      await tester.tap(find.byKey(const Key('menu-select')));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('composer-field')), findsOneWidget, reason: 'still in the conversation');
      expect(find.byKey(const Key('sel-close')), findsNothing);
    });
  });
}

Map<String, dynamic> pollMsg({bool multiple = false, bool closed = false, bool canVote = true, bool resultsHidden = false, List<String> mine = const <String>[]}) => msg('poll1', body: 'وين نتغدى؟', extra: <String, dynamic>{
      'kind': 'POLL',
      'poll': <String, dynamic>{
        'id': 'p1',
        'multiple': multiple,
        'anonymous': false,
        'closed': closed,
        'voters': mine.isEmpty ? 0 : 1,
        'canVote': canVote,
        if (resultsHidden) 'resultsHidden': true,
        'options': <Object>[
          <String, dynamic>{'id': 'o1', 'text': 'مطعم', 'count': 0, 'percent': 0, 'mine': mine.contains('o1')},
          <String, dynamic>{'id': 'o2', 'text': 'بيت', 'count': 0, 'percent': 0, 'mine': mine.contains('o2')},
        ],
      },
    });

void cardTests() {
  group('polls and checklists in a bubble', () {
    testWidgets('a poll: the question and its options; a tap votes and the bubble shows the site\'s answer; the same tap again withdraws', (tester) async {
      final s = await openChat(tester, messages: <Map<String, dynamic>>[pollMsg()]);
      expect(find.text('وين نتغدى؟'), findsOneWidget);
      expect(find.text(tr('chatc.poll.kind.single')), findsOneWidget);
      await tester.tap(find.byKey(const Key('poll-option-o1')));
      await tester.pumpAndSettle();
      expect(s.server.told['PUT /api/chat/messages/poll1/poll/vote'], <String, Object?>{'optionIds': <String>['o1']});
      expect(find.text('100%'), findsOneWidget);
      expect(find.byKey(const Key('poll-withdraw')), findsOneWidget);
      await tester.tap(find.byKey(const Key('poll-withdraw')));
      await tester.pumpAndSettle();
      expect(s.server.told['PUT /api/chat/messages/poll1/poll/vote'], <String, Object?>{'optionIds': <String>[]});
      expect(find.byKey(const Key('poll-withdraw')), findsNothing);
    });

    testWidgets('a multiple-choice poll adds and removes options one by one', (tester) async {
      final s = await openChat(tester, messages: <Map<String, dynamic>>[pollMsg(multiple: true, mine: <String>['o1'])]);
      await tester.tap(find.byKey(const Key('poll-option-o2')));
      await tester.pumpAndSettle();
      expect(s.server.told['PUT /api/chat/messages/poll1/poll/vote'], <String, Object?>{'optionIds': <String>['o1', 'o2']});
      await tester.tap(find.byKey(const Key('poll-option-o1')));
      await tester.pumpAndSettle();
      expect(s.server.told['PUT /api/chat/messages/poll1/poll/vote'], <String, Object?>{'optionIds': <String>['o2']});
    });

    testWidgets('a closed poll, and a person who may not vote, send nothing; a refusal is told in the site\'s words', (tester) async {
      final s = await openChat(tester, messages: <Map<String, dynamic>>[pollMsg(closed: true)]);
      expect(find.text(tr('chatc.poll.closed')), findsOneWidget);
      await tester.tap(find.byKey(const Key('poll-option-o1')));
      await tester.pumpAndSettle();
      expect(s.api.calls.where((c) => c.contains('/poll/vote')), isEmpty);
    });

    testWidgets('a vote the site refuses says so', (tester) async {
      final s = await openChat(tester, messages: <Map<String, dynamic>>[pollMsg()], setUp: (s) => s.voteRefusal = failureOf(400, '{"error":"validation_failed","message":"chat.e.poll_closed"}'));
      await tester.tap(find.byKey(const Key('poll-option-o1')));
      await tester.pumpAndSettle();
      expect(s.api.calls, contains('PUT /api/chat/messages/poll1/poll/vote'));
      expect(find.text(tr('chat.e.poll_closed')), findsOneWidget);
    });

    testWidgets('a checklist: the items with their ticks and «1 من 3»; a tap ticks and the progress follows the site\'s answer', (tester) async {
      final list = msg('cl1', body: 'مشتريات', extra: <String, dynamic>{
        'kind': 'CHECKLIST',
        'checklist': <String, dynamic>{
          'id': 'c1',
          'canTick': true,
          'done': 1,
          'total': 3,
          'items': <Object>[
            <String, dynamic>{'id': 'i1', 'text': 'خبز', 'done': true},
            <String, dynamic>{'id': 'i2', 'text': 'حليب', 'done': false},
            <String, dynamic>{'id': 'i3', 'text': 'جبنة', 'done': false},
          ],
        },
      });
      final s = await openChat(tester, messages: <Map<String, dynamic>>[list]);
      expect(find.text(tr('chatcl.progress', {'done': 1, 'total': 3})), findsOneWidget);
      await tester.tap(find.byKey(const Key('check-item-i2')));
      await tester.pumpAndSettle();
      expect(s.server.told['PUT /api/chat/messages/cl1/checklist/items/i2'], <String, Object?>{'done': true});
      expect(find.text(tr('chatcl.progress', {'done': 2, 'total': 3})), findsOneWidget);
    });
  });
}
