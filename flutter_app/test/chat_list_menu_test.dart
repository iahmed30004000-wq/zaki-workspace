import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/chat/mute.dart';
import 'package:zaki_workspace/src/chat/ui/chat_list_screen.dart' show ChatListScreen;
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';
import 'package:zaki_workspace/src/work/ui/work_widgets.dart' show toast;

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';

Future<({FakeApi api, FakeChatServer server})> openList(WidgetTester tester, {void Function(FakeChatServer s)? setUp}) async {
  final api = FakeApi(signedIn: true);
  final server = FakeChatServer(api);
  server.rows = <Map<String, dynamic>>[
    row('dm1', title: 'سارة', unread: 3, lastBody: 'كيفك؟', at: '2026-12-12T08:00:00.000Z'),
    row('g1', kind: 'GROUP', title: 'فريق المبيعات', lastBody: 'تمام', at: '2026-12-11T08:00:00.000Z'),
  ];
  server.messages['dm1'] = <Map<String, dynamic>>[msg('m1', body: 'مرحبا')];
  server.header('dm1');
  server.messages['dm-u2'] = <Map<String, dynamic>>[];
  server.header('dm-u2', title: 'خالد');
  server.messages['new-group'] = <Map<String, dynamic>>[];
  server.header('new-group', kind: 'GROUP', title: 'مشروع');
  server.directory = <Map<String, dynamic>>[
    <String, dynamic>{'userId': 'u2', 'role': 'MEMBER', 'user': <String, dynamic>{'id': 'u2', 'name': 'خالد', 'jobTitle': 'محاسب', 'avatarUrl': null}},
    <String, dynamic>{'userId': 'u3', 'role': 'MEMBER', 'user': <String, dynamic>{'id': 'u3', 'name': 'ليلى', 'jobTitle': 'مصممة', 'avatarUrl': null}},
  ];
  setUp?.call(server);
  final r = rig(api: api);
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
  return (api: api, server: server);
}

Future<void> rowMenu(WidgetTester tester, String id) async {
  await tester.longPress(find.byKey(ValueKey<String>(id)));
  await tester.pumpAndSettle();
}

void main() {
  group('the list row menu', () {
    testWidgets('mark as read: the badge goes at once and the read mark is sent up to the last message', (tester) async {
      final s = await openList(tester);
      final badge = find.descendant(of: find.byKey(const ValueKey<String>('dm1')), matching: find.text('3'));
      expect(badge, findsOneWidget);
      await rowMenu(tester, 'dm1');
      expect(find.text(tr('chatps.mark_read')), findsOneWidget);
      await tester.tap(find.byKey(const Key('row-read')));
      await tester.pumpAndSettle();
      expect(s.server.readMarks, contains('dm1:last-dm1'));
      expect(badge, findsNothing);
    });

    testWidgets('a read chat offers «علّم كغير مقروء»: the hand mark is drawn and told to the site', (tester) async {
      final s = await openList(tester);
      await rowMenu(tester, 'g1');
      expect(find.text(tr('chatps.mark_unread')), findsOneWidget);
      await tester.tap(find.byKey(const Key('row-read')));
      await tester.pumpAndSettle();
      expect(s.server.told['PUT /api/chat/conversations/g1/me'], <String, Object?>{'markedUnread': true});
      await rowMenu(tester, 'g1');
      expect(find.text(tr('chatps.mark_read')), findsOneWidget, reason: 'now marked: the menu offers the way back');
    });

    testWidgets('archive moves the chat out of the main list and tells the site', (tester) async {
      final s = await openList(tester);
      await rowMenu(tester, 'g1');
      await tester.tap(find.byKey(const Key('row-archive')));
      await tester.pumpAndSettle();
      expect(s.server.told['PUT /api/chat/conversations/g1/me'], <String, Object?>{'archived': true});
      expect(find.byKey(const ValueKey<String>('g1')), findsNothing);
      expect(find.byKey(const ValueKey<String>('dm1')), findsOneWidget);
    });

    testWidgets('mute offers the site\'s five lengths; a choice mutes until then, and the menu then lifts it', (tester) async {
      final s = await openList(tester);
      await rowMenu(tester, 'g1');
      await tester.tap(find.byKey(const Key('row-mute')));
      await tester.pumpAndSettle();
      for (final p in mutePresets) {
        expect(find.byKey(Key('mute-${p.key}')), findsOneWidget);
      }
      final before = DateTime.now().toUtc();
      await tester.tap(find.byKey(const Key('mute-hours8')));
      await tester.pumpAndSettle();
      final until = DateTime.parse((s.server.told['PUT /api/chat/conversations/g1/me'] as Map)['mutedUntil'] as String);
      expect(until.difference(before).inMinutes, inInclusiveRange(479, 481));
      await rowMenu(tester, 'g1');
      expect(find.text(tr('chatps.unmute')), findsOneWidget);
      await tester.tap(find.byKey(const Key('row-mute')));
      await tester.pumpAndSettle();
      expect((s.server.told['PUT /api/chat/conversations/g1/me'] as Map).containsKey('mutedUntil'), isTrue);
      expect((s.server.told['PUT /api/chat/conversations/g1/me'] as Map)['mutedUntil'], isNull, reason: 'null lifts the mute');
    });

    testWidgets('a refusal (the pin limit) puts the row back and says why in the site\'s words', (tester) async {
      final s = await openList(tester, setUp: (s) => s.meRefusal = failureOf(400, '{"error":"validation_failed","details":[{"message":"chatps.pins_full"}]}'));
      await rowMenu(tester, 'g1');
      await tester.tap(find.byKey(const Key('row-pin')));
      await tester.pumpAndSettle();
      expect(s.api.calls, contains('PUT /api/chat/conversations/g1/me'));
      expect(find.text(tr('chatps.pins_full')), findsOneWidget);
      await rowMenu(tester, 'g1');
      expect(find.text(tr('chatui.menu.pin')), findsOneWidget, reason: 'still unpinned');
    });

    testWidgets('the refusal replaces a toast already on screen at once, as every word of the places does (step 7h)', (tester) async {
      await openList(tester, setUp: (s) => s.meRefusal = failureOf(400, '{"error":"validation_failed","details":[{"message":"chatps.pins_full"}]}'));
      toast(tester.element(find.byType(ChatListScreen)), 'older');
      await tester.pumpAndSettle();
      await rowMenu(tester, 'g1');
      await tester.tap(find.byKey(const Key('row-pin')));
      await tester.pumpAndSettle();
      expect(find.text('older'), findsNothing, reason: 'not queued behind it for its four seconds');
      expect(find.text(tr('chatps.pins_full')), findsOneWidget);
    });
  });

  group('a new chat', () {
    testWidgets('«رسالة جديدة»: the colleagues of the directory, a search narrows, one tap opens the private chat', (tester) async {
      final s = await openList(tester);
      await tester.tap(find.byKey(const Key('new-chat')));
      await tester.pumpAndSettle();
      expect(find.text(tr('chath.dm.title')), findsOneWidget);
      expect(find.byKey(const Key('person-u2')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('people-search')), 'ليلى');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('person-u2')), findsNothing);
      await tester.enterText(find.byKey(const Key('people-search')), 'محاسب');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('person-u2')));
      await tester.pumpAndSettle();
      expect(s.server.told['POST /api/chat/conversations'], <String, Object?>{'kind': 'DM', 'userId': 'u2'});
      expect(find.byKey(const Key('conv-back')), findsOneWidget, reason: 'the new chat is open');
      expect(find.text('خالد'), findsWidgets);
    });

    testWidgets('«مجموعة جديدة» on a phone lying down (640 x 360) with the keyboard up: the sheet scrolls, nothing overflows, the create button is reachable', (tester) async {
      await openList(tester);
      tester.view.physicalSize = const Size(1280, 720);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('new-chat')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('new-group')));
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 300); // 150 points
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'the column did not scroll: it overflowed');
      await tester.scrollUntilVisible(find.byKey(const Key('group-create')), 60, scrollable: find.descendant(of: find.byKey(const Key('new-chat-scroll')), matching: find.byType(Scrollable)).first);
      expect(tester.getRect(find.byKey(const Key('group-create'))).bottom, lessThanOrEqualTo(360 - 150 + 0.5), reason: 'above the keyboard');
    });

    testWidgets('what is typed in the search and its focus survive the keyboard making the sheet tight (the layout changes, the field is the same field)', (tester) async {
      await openList(tester);
      tester.view.physicalSize = const Size(800, 1200); // 400 x 600: the sheet is 462 high with no keyboard (room), 320 with a 280 keyboard (tight)
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('new-chat')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('new-chat-scroll')), findsNothing, reason: 'with room: the column, the list under it');
      await tester.tap(find.byKey(const Key('people-search')));
      await tester.enterText(find.byKey(const Key('people-search')), 'خالد');
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 560); // 280 points of keyboard
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('new-chat-scroll')), findsOneWidget, reason: 'the keyboard made it tight: the sheet scrolls');
      expect(tester.widget<TextField>(find.byKey(const Key('people-search'))).focusNode?.hasFocus ?? FocusManager.instance.primaryFocus != null, isTrue, reason: 'the field kept its focus');
      expect(find.descendant(of: find.byKey(const Key('people-search')), matching: find.text('خالد')), findsOneWidget, reason: 'and its text');
      expect(find.byKey(const Key('person-u3')), findsNothing, reason: 'the search still filters the list');
    });

    testWidgets('«مجموعة جديدة»: a name of two letters, at least one person, then it is created and opens', (tester) async {
      final s = await openList(tester);
      await tester.tap(find.byKey(const Key('new-chat')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('new-group')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('group-create')));
      await tester.pumpAndSettle();
      expect(find.text(tr('chath.group.name_hint')), findsWidgets);
      await tester.enterText(find.byKey(const Key('group-name')), 'مشروع');
      await tester.tap(find.byKey(const Key('group-create')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('new-chat-error')), findsOneWidget);
      expect(find.text(tr('chath.group.needs_people')), findsOneWidget);
      expect(s.api.calls.where((c) => c == 'POST /api/chat/conversations'), isEmpty, reason: 'nothing is asked of the site until the form is complete');
      await tester.tap(find.byKey(const Key('person-u2')));
      await tester.tap(find.byKey(const Key('person-u3')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('group-create')));
      await tester.pumpAndSettle();
      expect(s.server.told['POST /api/chat/conversations'], <String, Object?>{'kind': 'GROUP', 'title': 'مشروع', 'memberIds': <String>['u2', 'u3']});
      expect(find.byKey(const Key('conv-back')), findsOneWidget);
    });

    testWidgets('a directory that cannot be loaded says so and retrying loads it', (tester) async {
      final s = await openList(tester, setUp: (s) => s.directory = null);
      await tester.tap(find.byKey(const Key('new-chat')));
      await tester.pumpAndSettle();
      expect(find.text(tr('chath.dm.load_failed')), findsOneWidget);
      s.server.directory = <Map<String, dynamic>>[
        <String, dynamic>{'userId': 'u2', 'role': 'MEMBER', 'user': <String, dynamic>{'id': 'u2', 'name': 'خالد', 'jobTitle': null, 'avatarUrl': null}},
      ];
      await tester.tap(find.byKey(const Key('people-retry')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('person-u2')), findsOneWidget);
    });
  });
}
