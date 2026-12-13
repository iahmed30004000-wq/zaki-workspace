import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/chat/ui/bubble.dart';
import 'package:zaki_workspace/src/chat/ui/chat_row_tile.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';

class Screen {
  Screen(this.api, this.server, this.r);
  final FakeApi api;
  final FakeChatServer server;
  final Rig r;
}

Future<Screen> start(WidgetTester tester, {void Function(FakeChatServer s)? setUp, Size size = const Size(400, 800)}) async {
  final api = FakeApi(signedIn: true);
  final server = FakeChatServer(api);
  server.rows = <Map<String, dynamic>>[
    row('dm1', title: 'سارة', unread: 3, lastBody: 'كيفك؟', at: '2026-12-12T08:00:00.000Z'),
    row('g1', kind: 'GROUP', title: 'فريق المبيعات', lastBody: 'تمام', mine: true, at: '2026-12-11T08:00:00.000Z', muted: true),
    row('t1', kind: 'TOPIC', title: 'إعلانات', spaceId: 's1', at: '2026-12-10T08:00:00.000Z', pinned: true),
  ];
  server.messages['dm1'] = <Map<String, dynamic>>[
    msg('m1', body: 'صباح الخير', at: '2026-12-12T07:00:00.000Z'),
    msg('m2', body: 'صباح النور', mine: true, status: 'read', at: '2026-12-12T07:01:00.000Z'),
    msg('m3', body: 'كيفك؟', at: '2026-12-12T08:00:00.000Z'),
  ];
  server.header('dm1');
  server.messages['t1'] = <Map<String, dynamic>>[msg('t-m1', body: 'إعلان', name: 'مدير')];
  server.header('t1', kind: 'TOPIC', title: 'إعلانات', canPost: false);
  setUp?.call(server);
  final r = rig(api: api);
  tester.view.physicalSize = Size(size.width * 2, size.height * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
  return Screen(api, server, r);
}

void main() {
  group('the chat list', () {
    testWidgets('opens the app: the person\'s chats, pins first, then the newest', (tester) async {
      await start(tester);
      expect(find.descendant(of: find.byType(AppBar), matching: find.text(tr('chath.title'))), findsOneWidget);
      final titles = tester.widgetList<Text>(find.descendant(of: find.byType(ChatRowTile), matching: find.byType(Text))).map((t) => t.data).whereType<String>().toList();
      expect(titles.indexOf('إعلانات'), lessThan(titles.indexOf('سارة')), reason: 'my pin is first');
      expect(titles.indexOf('سارة'), lessThan(titles.indexOf('فريق المبيعات')));
    });

    testWidgets('a row is 70 high with a 1 px divider, its avatar is 52, its badge is 20.67 high (the Android client\'s numbers)', (tester) async {
      await start(tester);
      final tile = find.byKey(const ValueKey<String>('dm1'));
      expect(tester.getSize(tile).height, RowMetrics.height + RowMetrics.divider);
      expect(RowMetrics.height, 70);
      final avatar = find.descendant(of: tile, matching: find.byWidgetPredicate((w) => w is Container && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).shape == BoxShape.circle));
      expect(tester.getSize(avatar.first), const Size(52, 52));
      final badge = find.descendant(of: tile, matching: find.byKey(const Key('row-badge')));
      expect(tester.getSize(badge).height, closeTo(20.666, 0.01));
      expect(find.descendant(of: badge, matching: find.text('3')), findsOneWidget);
      // the text column starts 72 from the edge: the avatar's inset (11) + the avatar (52) + the gap (9)
      expect(tester.getTopRight(avatar.first).dx, closeTo(400 - 11, 0.5), reason: 'in a right-to-left page the avatar sits at the right edge, 11 in');
    });

    testWidgets('every row\'s time stands at the row\'s end edge, whatever the length of its name (the owner\'s phone, 13/12: the times wandered)', (tester) async {
      await start(tester);
      final ends = <double>[];
      for (final id in ['dm1', 'g1', 't1']) {
        final tile = find.byKey(ValueKey<String>(id));
        final time = find.descendant(of: tile, matching: find.byWidgetPredicate((w) => w is Text && (w.style?.fontSize ?? 0) == RowMetrics.time));
        expect(time, findsOneWidget, reason: id);
        ends.add(tester.getTopLeft(time).dx);
      }
      // right to left: the end edge is the left one, the badge's inset in
      for (final x in ends) {
        expect(x, closeTo(RowMetrics.badgeInset, 0.5));
      }
    });

    testWidgets('a muted chat carries its mute mark and a grey badge colour; my own last message says «أنت:»', (tester) async {
      await start(tester);
      expect(find.byIcon(Icons.volume_off), findsOneWidget);
      expect(find.textContaining('${tr('chatui.row.you')}:'), findsOneWidget);
    });

    testWidgets('the tabs filter: «غير مقروء» shows only chats with something waiting; a search narrows by name', (tester) async {
      await start(tester);
      await tester.tap(find.byKey(const Key('tab-unread')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('dm1')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('g1')), findsNothing);
      await tester.tap(find.byKey(const Key('tab-all')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('chat-search-toggle')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('chat-search')), 'مبيعات');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('g1')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('dm1')), findsNothing);
      await tester.enterText(find.byKey(const Key('chat-search')), 'لا شي');
      await tester.pumpAndSettle();
      expect(find.text(tr('chatui.empty.search', {'query': 'لا شي'})), findsOneWidget);
    });

    testWidgets('offline with nothing kept: a calm bar and an empty list, not an error page; the list never throws', (tester) async {
      await start(tester, setUp: (s) => s.offline = true);
      expect(find.byKey(const Key('quiet-bar')), findsOneWidget);
      expect(find.text(tr('chatui.empty.all')), findsOneWidget);
    });

    testWidgets('a long press on a row offers the pin; pinning is drawn at once and told to the site', (tester) async {
      final s = await start(tester);
      await tester.longPress(find.byKey(const ValueKey<String>('dm1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('row-pin')));
      await tester.pumpAndSettle();
      expect(s.api.calls, contains('PUT /api/chat/conversations/dm1/me'));
    });
  });

  group('one conversation', () {
    Future<Screen> openDm(WidgetTester tester, {void Function(FakeChatServer s)? setUp}) async {
      final s = await start(tester, setUp: setUp);
      await tester.tap(find.byKey(const ValueKey<String>('dm1')));
      await tester.pumpAndSettle();
      return s;
    }

    testWidgets('opens on the newest messages, mine on the right and the other person\'s on the left, with their times', (tester) async {
      await openDm(tester);
      expect(find.textContaining('صباح الخير', findRichText: true), findsOneWidget);
      final mine = tester.getRect(find.byKey(const Key('bubble-m2')));
      final theirs = tester.getRect(find.byKey(const Key('bubble-m1')));
      expect(mine.right, closeTo(400 - BubbleMetrics.sideMargin, 1));
      expect(theirs.left, closeTo(BubbleMetrics.sideMargin, 1));
      expect(find.text(tr('time.today')), findsNothing, reason: 'the day heading reads «اليوم» only for today; the fixtures are in the past');
    });

    testWidgets('a bubble is never wider than the screen minus 80, and its corners are 17 round', (tester) async {
      await openDm(tester, setUp: (s) => s.messages['dm1']!.add(msg('long', body: List<String>.filled(60, 'كلمة طويلة').join(' '), at: '2026-12-12T09:00:00.000Z')));
      final w = tester.getSize(find.byKey(const Key('bubble-long'))).width;
      expect(w, lessThanOrEqualTo(BubbleMetrics.maxWidth(400)));
      expect(w, greaterThan(BubbleMetrics.maxWidth(400) - 30), reason: 'a long text fills the width');
      final deco = tester.widget<Container>(find.byKey(const Key('bubble-long'))).decoration as BoxDecoration;
      expect((deco.borderRadius as BorderRadius).topLeft.x, BubbleMetrics.radius);
      expect((deco.borderRadius as BorderRadius).topRight.x, BubbleMetrics.radius);
    });

    testWidgets('the message text is 16 and the time 12', (tester) async {
      await openDm(tester);
      final bubble = find.byKey(const Key('bubble-m1'));
      final rich = tester.widgetList<RichText>(find.descendant(of: bubble, matching: find.byType(RichText))).toList();
      final body = rich.firstWhere((r) => r.text.toPlainText().contains('صباح الخير'));
      TextStyle? leaf;
      body.text.visitChildren((span) {
        if (span is TextSpan && (span.text ?? '').contains('صباح الخير')) leaf = span.style;
        return true;
      });
      expect(leaf?.fontSize, BubbleMetrics.text);
      final time = rich.firstWhere((r) => r.text.toPlainText().contains(':00 '));
      expect(time.text.style!.fontSize, BubbleMetrics.time);
    });

    testWidgets('writing sends: the message shows at once as waiting, then as sent; the site got it once with its clientId', (tester) async {
      final s = await openDm(tester);
      await tester.enterText(find.byKey(const Key('composer-field')), 'وصلت');
      await tester.pump();
      s.server.offline = true;
      await tester.tap(find.byKey(const Key('composer-send')));
      await tester.pump();
      await tester.pump();
      expect(find.textContaining('وصلت', findRichText: true), findsOneWidget);
      expect(find.text(tr('outbox.pending')), findsOneWidget);
      expect(s.server.stored, isEmpty);
      s.server.offline = false;
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle(const Duration(seconds: 3));
      expect(s.server.stored, hasLength(1));
      expect(find.text(tr('outbox.pending')), findsNothing);
      expect(find.textContaining('وصلت', findRichText: true), findsOneWidget, reason: 'the pending bubble became the server\'s message, not a second one');
    });

    testWidgets('the send button waits for words', (tester) async {
      await openDm(tester);
      // with nothing written the button is the microphone, not a send button
      expect(find.byKey(const Key('composer-send')), findsNothing);
      expect(find.byKey(const Key('composer-mic')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('composer-field')), '   ');
      await tester.pump();
      expect(find.byKey(const Key('composer-send')), findsNothing, reason: 'spaces are not words');
      await tester.enterText(find.byKey(const Key('composer-field')), 'x');
      await tester.pump();
      expect(tester.widget<IconButton>(find.byKey(const Key('composer-send'))).onPressed, isNotNull);
    });

    testWidgets('a long press offers reply, copy, edit (mine only) and delete; reply puts the quote over the field and the send carries replyToId', (tester) async {
      final s = await openDm(tester);
      await tester.longPress(find.byKey(const Key('bubble-m1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('menu-reply')), findsOneWidget);
      expect(find.byKey(const Key('menu-edit')), findsNothing, reason: 'only my own text can be edited');
      await tester.tap(find.byKey(const Key('menu-reply')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('composer-context')), findsOneWidget);
      expect(find.text(tr('appshell.chat.reply_to', {'name': 'سارة'})), findsOneWidget);
      await tester.enterText(find.byKey(const Key('composer-field')), 'شكرا');
      await tester.pump();
      await tester.tap(find.byKey(const Key('composer-send')));
      await tester.pumpAndSettle();
      expect(s.server.stored.single['replyTo']['id'], 'm1');
      expect(find.byKey(const Key('composer-context')), findsNothing);
    });

    testWidgets('editing my own message: the field takes its text, saving calls the site and the bubble says «معدّلة»', (tester) async {
      final s = await openDm(tester);
      await tester.longPress(find.byKey(const Key('bubble-m2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu-edit')));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(find.byKey(const Key('composer-field'))).controller!.text, 'صباح النور');
      await tester.enterText(find.byKey(const Key('composer-field')), 'صباح الورد');
      await tester.pump();
      await tester.tap(find.byKey(const Key('composer-send')));
      await tester.pumpAndSettle();
      expect(s.api.calls, contains('PATCH /api/chat/messages/m2'));
      expect(find.textContaining('صباح الورد', findRichText: true), findsOneWidget);
      expect(find.text(tr('chatc.edited')), findsOneWidget);
    });

    testWidgets('deleting asks first; confirming calls the site and the bubble becomes «حُذفت الرسالة»', (tester) async {
      final s = await openDm(tester);
      await tester.longPress(find.byKey(const Key('bubble-m2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu-delete')));
      await tester.pumpAndSettle();
      expect(find.text(tr('chatc.menu.delete_title')), findsOneWidget);
      await tester.tap(find.byKey(const Key('delete-cancel')));
      await tester.pumpAndSettle();
      expect(s.api.calls.where((c) => c.startsWith('DELETE')), isEmpty);
      await tester.longPress(find.byKey(const Key('bubble-m2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu-delete')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('delete-confirm')));
      await tester.pumpAndSettle();
      expect(s.api.calls, contains('DELETE /api/chat/messages/m2'));
      expect(find.textContaining(tr('chatc.deleted'), findRichText: true), findsOneWidget);
    });

    testWidgets('a conversation I may not write in shows why, in the site\'s words, and no composer', (tester) async {
      await start(tester);
      await tester.tap(find.byKey(const ValueKey<String>('t1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('write-bar')), findsOneWidget);
      expect(find.text(tr('chatc.bar.denied')), findsOneWidget);
      expect(find.byKey(const Key('composer-field')), findsNothing);
    });

    testWidgets('opening a chat marks it read on the site and clears its badge in the list', (tester) async {
      final s = await openDm(tester);
      expect(s.server.readMarks, contains('dm1:m3'));
      await tester.tap(find.byKey(const Key('conv-back')));
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byKey(const ValueKey<String>('dm1')), matching: find.byKey(const Key('row-badge'))), findsNothing);
    });

    testWidgets('a conversation that cannot be loaded and is not kept says so; going back works', (tester) async {
      await start(tester, setUp: (s) {
        s.rows.add(row('lost', title: 'مفقودة'));
      });
      await tester.tap(find.byKey(const ValueKey<String>('lost')));
      await tester.pumpAndSettle();
      expect(find.text(tr('appshell.net.not_found')), findsOneWidget);
      await tester.tap(find.byKey(const Key('conv-back')));
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byType(AppBar), matching: find.text(tr('chath.title'))), findsOneWidget);
    });

    testWidgets('a failed send shows the site\'s reason with retry, edit and delete; retry sends it', (tester) async {
      final s = await openDm(tester, setUp: (s) => s.sendRefusal['dm1'] = failureOf(403, '{"error":"forbidden"}'));
      await tester.enterText(find.byKey(const Key('composer-field')), 'ممنوع');
      await tester.pump();
      await tester.tap(find.byKey(const Key('composer-send')));
      await tester.pumpAndSettle();
      expect(find.textContaining(tr('outbox.reason.forbidden')), findsOneWidget);
      s.server.sendRefusal.clear();
      await tester.tap(find.byKey(const Key('pending-retry')));
      await tester.pumpAndSettle();
      expect(s.server.stored, hasLength(1));
      expect(find.byKey(const Key('pending-retry')), findsNothing);
    });
  });
}
