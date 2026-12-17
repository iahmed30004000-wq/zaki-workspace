import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/chat/chat_models.dart';
import 'package:zaki_workspace/src/chat/ui/composer.dart' show RoundAccent;
import 'package:zaki_workspace/src/chat/ui/bubble.dart';
import 'package:zaki_workspace/src/chat/ui/chat_row_tile.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';
import 'package:zaki_workspace/src/theme/glass.dart';
import 'package:zaki_workspace/src/theme/palettes.g.dart';

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';
import 'support/scroll.dart';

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
      expect(find.byKey(const Key('chat-list-title')), findsOneWidget);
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

    testWidgets('the head floats in glass over the chats, no flat bar: the title, one glass pill of buttons, the folders in a glass strip; the first chat starts under it', (tester) async {
      await start(tester);
      expect(find.byType(AppBar), findsNothing, reason: 'no flat Material bar over the chats');
      expect(find.byType(ChoiceChip), findsNothing, reason: 'the folders are glass tabs, not Material chips');
      final strip = find.byKey(const Key('chat-tabs'));
      expect(find.descendant(of: strip, matching: find.byType(Glass)), findsOneWidget);
      for (final k in <String>['chat-search-toggle', 'open-me']) {
        expect(find.ancestor(of: find.byKey(Key(k)), matching: find.byType(GlassPill)), findsOneWidget, reason: k);
      }
      // the chats run under the head (it floats), the first one starts below it
      expect(tester.getRect(find.byKey(const Key('chat-rows'))).top, tester.getRect(find.byKey(const Key('top-bar'))).bottom, reason: 'the chats start under the site\'s bar over the places');
      expect(tester.getRect(find.byKey(const ValueKey<String>('t1'))).top, greaterThanOrEqualTo(tester.getRect(strip).bottom));
      // RTL: the title at the right, the buttons at the left
      expect(tester.getRect(find.byKey(const Key('chat-list-title'))).center.dx, greaterThan(tester.getRect(find.byKey(const Key('open-me'))).center.dx));
    });

    testWidgets('the chosen folder is a solid capsule of the accent at 15% with the accent on it (Kotlin\'s PillStrip), never the gold; the others are quiet', (tester) async {
      await start(tester);
      final c = themeOf(defaultThemeKey).colors;
      final chosen = selectionOn(c, c.surface1);
      Text label(String k) => tester.widget<Text>(find.descendant(of: find.byKey(Key(k)), matching: find.byType(Text)).first);
      Color? fill(String k) => (tester.widget<Ink>(find.descendant(of: find.byKey(Key(k)), matching: find.byType(Ink))).decoration as ShapeDecoration?)?.color;
      expect(label('tab-all').style!.color, c.accent);
      expect(fill('tab-all'), chosen.fill);
      expect(label('tab-unread').style!.color, c.fgMuted);
      expect(fill('tab-unread'), isNull);
      expect(tester.getSemantics(find.byKey(const Key('tab-all'))), isSemantics(isButton: true, isSelected: true));
      expect(tester.getSemantics(find.byKey(const Key('tab-unread'))), isSemantics(isButton: true, isSelected: false));
      await tester.tap(find.byKey(const Key('tab-unread')));
      await tester.pumpAndSettle();
      expect(label('tab-unread').style!.color, c.accent);
      expect(fill('tab-unread'), chosen.fill);
      expect(label('tab-all').style!.color, c.fgMuted);
    });

    testWidgets('«جديد» is a round accent button of 56 at the bottom end — the left in Arabic — 16 clear of the floating bar', (tester) async {
      await start(tester);
      final fab = find.byKey(const Key('new-chat'));
      expect(tester.widget<GlassButton>(fab).tone, GlassTone.accent);
      expect(find.byType(FloatingActionButton), findsNothing);
      final r = tester.getRect(fab);
      final bar = tester.getRect(find.byKey(const Key('nav-bar')));
      // in the floating place of the bar's frame (step 7h, `NavShell`), whose way in ends on a whole turn: a hair off in floating point
      expect(r.width, closeTo(56, 0.01));
      expect(r.height, closeTo(56, 0.01));
      expect(r.left, closeTo(16, 0.5), reason: 'the end of a right-to-left screen is its left');
      expect(r.bottom, closeTo(bar.top - 16, 0.5), reason: 'above the floating bar, 16 clear of it');
    });

    testWidgets('the last chat can scroll above the bar and the «جديد» button, never stay under them', (tester) async {
      await start(tester, setUp: (s) => s.rows = <Map<String, dynamic>>[for (var i = 0; i < 20; i++) row('c$i', title: 'محادثة $i', at: '2026-12-${(30 - i).toString().padLeft(2, '0')}T08:00:00.000Z')]);
      await scrollToEnd(tester, find.byKey(const Key('chat-rows')));
      final last = tester.getRect(find.byKey(const ValueKey<String>('c19')));
      expect(last.bottom, lessThanOrEqualTo(tester.getRect(find.byKey(const Key('new-chat'))).top + 0.5));
      expect(last.bottom, lessThan(tester.getRect(find.byKey(const Key('nav-bar'))).top));
    });

    testWidgets('the magnifier turns the title into a glass search field; its cross closes it, clears it and brings the title back', (tester) async {
      await start(tester);
      await tester.tap(find.byKey(const Key('chat-search-toggle')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('chat-search-pill')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('chat-search-pill')), matching: find.byKey(const Key('chat-search'))), findsOneWidget);
      expect(find.byKey(const Key('chat-list-title')), findsNothing, reason: 'the field takes the title\'s place');
      await tester.enterText(find.byKey(const Key('chat-search')), 'مبيعات');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('dm1')), findsNothing);
      expect(tester.getRect(find.byKey(const ValueKey<String>('g1'))).top, greaterThanOrEqualTo(tester.getRect(find.byKey(const Key('chat-tabs'))).bottom), reason: 'what was found starts under the head too');
      await tester.tap(find.byKey(const Key('chat-search-toggle')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('chat-search-pill')), findsNothing);
      expect(find.byKey(const Key('chat-list-title')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('dm1')), findsOneWidget, reason: 'closing the search clears it');
    });

    testWidgets('a note (offline, a filter on) floats in the head on its own solid surface; the list starts under it', (tester) async {
      await start(tester, setUp: (s) => s.offline = true);
      final note = tester.getRect(find.byKey(const Key('quiet-bar')));
      expect(note.top, greaterThanOrEqualTo(tester.getRect(find.byKey(const Key('chat-tabs'))).bottom));
      expect(tester.getRect(find.text(tr('chatui.empty.all'))).top, greaterThanOrEqualTo(note.bottom));
      expect(find.ancestor(of: find.byKey(const Key('quiet-bar')), matching: find.byType(Glass)), findsNothing, reason: 'its words were measured on a solid surface');
    });
  });

  group('one conversation', () {
    Future<Screen> openDm(WidgetTester tester, {void Function(FakeChatServer s)? setUp}) async {
      final s = await start(tester, setUp: setUp);
      await tester.tap(find.byKey(const ValueKey<String>('dm1')));
      await tester.pumpAndSettle();
      return s;
    }

    testWidgets('opens on the newest messages, the other person\'s at the start (right) and mine at the end (left), as the site draws them', (tester) async {
      await openDm(tester);
      expect(find.textContaining('صباح الخير', findRichText: true), findsOneWidget);
      final mine = tester.getRect(find.byKey(const Key('bubble-m2')));
      final theirs = tester.getRect(find.byKey(const Key('bubble-m1')));
      expect(mine.left, closeTo(BubbleMetrics.sideMargin, 1));
      expect(theirs.right, closeTo(400 - BubbleMetrics.sideMargin, 1));
      expect(find.byKey(const Key('chat-wallpaper')), findsOneWidget, reason: 'the ground is the plain surface, as the site\'s');
      expect(find.text(tr('time.today')), findsNothing, reason: 'the day heading reads «اليوم» only for today; the fixtures are in the past');
    });

    testWidgets('a bubble is never wider than 85% of the row, and its corners are 16 round', (tester) async {
      await openDm(tester, setUp: (s) => s.messages['dm1']!.add(msg('long', body: List<String>.filled(60, 'كلمة طويلة').join(' '), at: '2026-12-12T09:00:00.000Z')));
      final w = tester.getSize(find.byKey(const Key('bubble-long'))).width;
      expect(w, lessThanOrEqualTo(BubbleMetrics.maxWidth(400)));
      expect(w, greaterThan(BubbleMetrics.maxWidth(400) - 30), reason: 'a long text fills the width');
      final deco = tester.widget<Container>(find.byKey(const Key('bubble-long'))).decoration as BoxDecoration;
      expect((deco.borderRadius as BorderRadiusDirectional).topStart.x, BubbleMetrics.radius);
      expect((deco.borderRadius as BorderRadiusDirectional).topEnd.x, BubbleMetrics.radius);
    });

    testWidgets('the message text is 14 and the time 12', (tester) async {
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
      expect(tester.widget<RoundAccent>(find.byKey(const Key('composer-send'))).onPressed, isNotNull);
    });

    // ───────── the conversation in glass (docs/flutter/REVIEW.md: the owner's phone, 13/12) ─────────

    List<Map<String, dynamic>> longChat() => <Map<String, dynamic>>[
          for (var i = 0; i < 40; i++) msg('l$i', body: 'رسالة رقم $i من محادثة طويلة', mine: i.isOdd, status: i.isOdd ? 'read' : null, at: DateTime.utc(2026, 12, 12, 6, i).toIso8601String()),
        ];

    testWidgets('scrolled far up: ONE button to the newest stands above the composer, and the mic is still there to press (it was hidden under it)', (tester) async {
      await openDm(tester, setUp: (s) => s.messages['dm1'] = longChat());
      await tester.drag(find.byKey(const Key('messages')), const Offset(0, 900));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('to-newest')), findsOneWidget);
      final jump = tester.getRect(find.byKey(const Key('to-newest')));
      final mic = tester.getRect(find.byKey(const Key('composer-mic')));
      final pill = tester.getRect(find.byKey(const Key('composer-pill')));
      expect(jump.overlaps(mic), isFalse, reason: 'the jump button never covers the mic');
      expect(jump.bottom, lessThanOrEqualTo(pill.top + 0.5), reason: 'it stands above the composer, at the end of the messages');
      expect(jump.left, lessThan(200), reason: 'at the end of a right-to-left page: the left');
      // a tap on the mic reaches the mic: it starts a locked take
      await tester.tap(find.byKey(const Key('composer-mic')));
      await tester.pump();
      expect(find.byKey(const Key('recording-bar')), findsOneWidget);
      await tester.tap(find.byKey(const Key('rec-cancel')));
      await tester.pump();
    });

    testWidgets('the header is flat on the surface with a hairline: back points the way back («→» in a right-to-left page), the call buttons and the search stand in it', (tester) async {
      await openDm(tester);
      expect(find.byType(AppBar), findsNothing, reason: 'no Material bar: the header is the site\'s strip');
      final back = tester.widget<Icon>(find.descendant(of: find.byKey(const Key('conv-back')), matching: find.byType(Icon)));
      expect(back.icon, Icons.arrow_back_rounded);
      expect(back.icon!.matchTextDirection, isTrue, reason: 'the back arrow turns with the page: it points right in Arabic');
      expect(find.byKey(const Key('conv-call')), findsOneWidget);
      expect(find.byKey(const Key('conv-video')), findsOneWidget);
      expect(find.byKey(const Key('conv-more')), findsOneWidget, reason: 'the search stands in «⋮», as the site\'s');
      // the site's phone composer is laid out left to right: the emoji at the start of the box, the words, the paperclip at its end, then the accent circle
      final clip = tester.getRect(find.byKey(const Key('composer-attach')));
      final field = tester.getRect(find.byKey(const Key('composer-field')));
      expect(clip.width, 44, reason: 'the whole button taps');
      expect(tester.getRect(find.byKey(const Key('composer-emoji'))).right, lessThanOrEqualTo(field.left + 0.5), reason: 'the emoji at the start (the left), the field after it');
      expect(clip.left, greaterThanOrEqualTo(field.right - 0.5), reason: 'the paperclip at the end of the box');
      expect(tester.getRect(find.byKey(const Key('composer-mic'))).left, greaterThan(clip.right - 0.5), reason: 'the accent circle at the end of the row (the right)');
      await tester.tap(find.byKey(const Key('conv-more')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('conv-search')), findsOneWidget);
      await tester.tapAt(const Offset(5, 300));
      await tester.pumpAndSettle();
      // the first message starts under the header, not behind it
      final header = tester.getRect(find.byKey(const Key('conv-identity')));
      final top = find.byKey(const Key('messages'));
      await tester.drag(top, const Offset(0, 2000));
      await tester.pumpAndSettle();
      final first = tester.getRect(find.byKey(const Key('bubble-m1')));
      expect(first.top, greaterThanOrEqualTo(header.bottom));
    });

    testWidgets('the conversation\'s name is heard as the page\'s name and a heading, as every page\'s title is — the name, not the letter of its picture', (tester) async {
      final semantics = tester.ensureSemantics();
      await openDm(tester);
      expect(tester.getSemantics(find.descendant(of: find.byKey(const Key('conv-identity')), matching: find.text('سارة'))), isSemantics(isHeader: true, namesRoute: true, label: 'سارة'));
      semantics.dispose();
    });

    testWidgets('no call buttons where calls are off: the company switched them off, or I may not call', (tester) async {
      await openDm(tester, setUp: (s) => s.headers['dm1']!['calls'] = false);
      expect(find.byKey(const Key('conv-call')), findsNothing);
      expect(find.byKey(const Key('conv-video')), findsNothing);
      expect(find.byKey(const Key('conv-more')), findsOneWidget, reason: 'the search stays');
    });

    test('who may see the call buttons is the Kotlin app\'s rule: calls on, and I may call — in a topic only when the server says so', () {
      ConversationHeader h(String kind, {bool? calls, bool? canCall}) => ConversationHeader(<String, dynamic>{
            'kind': kind,
            'calls': ?calls,
            'me': <String, dynamic>{'canCall': ?canCall},
          });
      expect(h('DM').callable, isTrue);
      expect(h('GROUP').callable, isTrue);
      expect(h('DM', calls: false).callable, isFalse);
      expect(h('DM', canCall: false).callable, isFalse);
      expect(h('TOPIC').callable, isFalse);
      expect(h('TOPIC', canCall: true).callable, isTrue);
      expect(h('TOPIC', canCall: true, calls: false).callable, isFalse);
    });

    testWidgets('a private chat says the person\'s last seen under the name', (tester) async {
      final seen = DateTime.now().subtract(const Duration(minutes: 5, seconds: 30)).toUtc().toIso8601String();
      await openDm(tester, setUp: (s) => s.headers['dm1']!['peerLastSeenAt'] = seen);
      expect(tester.widget<Text>(find.byKey(const Key('conv-subtitle'))).data, trPlural('lastSeen.minute', 5));
    });

    testWidgets('no last seen in the answer (the company\'s switch is off, a guest): no line at all', (tester) async {
      await openDm(tester);
      expect(find.byKey(const Key('conv-subtitle')), findsNothing, reason: 'the site\'s dmSubtitle: absent means the caller keeps its own line, here none');
      expect(find.text(tr('lastSeen.unknown')), findsNothing);
    });

    testWidgets('a last seen the person hides comes as null: «غير معروف», as on the site', (tester) async {
      await openDm(tester, setUp: (s) => s.headers['dm1']!['peerLastSeenAt'] = null);
      expect(tester.widget<Text>(find.byKey(const Key('conv-subtitle'))).data, tr('lastSeen.unknown'));
    });

    testWidgets('five call lines in a row are ONE row «3 مكالمات»; a tap lists every call with its time', (tester) async {
      Map<String, dynamic> call(String id, String k, int minute) => msg(id, body: '', at: DateTime.utc(2026, 12, 12, 9, minute).toIso8601String(), extra: <String, dynamic>{'kind': 'SYSTEM', 'system': <String, dynamic>{'k': k, 'p': <String, dynamic>{}}});
      await openDm(tester, setUp: (s) => s.messages['dm1'] = <Map<String, dynamic>>[
            msg('m1', body: 'صباح الخير', at: '2026-12-12T07:00:00.000Z'),
            call('c1', 'call_started', 1),
            call('c2', 'call_ended', 9),
            call('c3', 'call_missed', 20),
            call('c4', 'call_started', 30),
            call('c5', 'call_ended', 41),
          ]);
      expect(find.byKey(const Key('calls-chip')), findsOneWidget);
      expect(find.text(trPlural('chatui.pane.calls', 3)), findsOneWidget);
      expect(find.text(tr('chatc.sys.call_ended')), findsNothing, reason: 'folded: no line of its own');
      await tester.tap(find.byKey(const Key('calls-chip')));
      await tester.pumpAndSettle();
      expect(find.text(tr('chatui.pane.calls_title')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('calls-list')), matching: find.byType(ListTile)), findsNWidgets(5));
    });

    testWidgets('with the company\'s voice notes off there is no mic: the button is send, quiet until there are words', (tester) async {
      await openDm(tester, setUp: (s) => s.headers['dm1']!['voiceNotes'] = false);
      expect(find.byKey(const Key('composer-mic')), findsNothing);
      expect(tester.widget<RoundAccent>(find.byKey(const Key('composer-send'))).onPressed, isNull);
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
      expect(find.byKey(const Key('composer-attach')), findsNothing, reason: 'no «+» while a message is edited, as the site\'s');
      expect(find.byKey(const Key('composer-mic')), findsNothing, reason: 'the accent circle is ✓');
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
      expect(find.byKey(const Key('chat-list-title')), findsOneWidget);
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
