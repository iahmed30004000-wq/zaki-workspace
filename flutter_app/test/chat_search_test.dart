import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/chat/ui/chat_list_screen.dart' show ChatListScreen;
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart' show failureOf;
import 'package:zaki_workspace/src/theme/glass.dart';
import 'package:zaki_workspace/src/work/ui/work_widgets.dart' show toast;

import 'support/back_arrow.dart';
import 'support/chat_fixtures.dart';
import 'support/fakes.dart';

List<Map<String, dynamic>> longChat() => <Map<String, dynamic>>[
      for (var i = 1; i <= 120; i++) msg('m$i', body: 'رسالة رقم $i', at: '2026-12-10T${(i ~/ 60 + 8).toString().padLeft(2, '0')}:${(i % 60).toString().padLeft(2, '0')}:00.000Z'),
    ];

/// The search of the conversation stands in the header's «⋮» menu, as the site's does on a phone.
Future<void> openConversationSearch(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('conv-more')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('conv-search')));
  await tester.pumpAndSettle();
}

Future<({FakeApi api, FakeChatServer server})> openApp(WidgetTester tester, {void Function(FakeChatServer s)? setUp}) async {
  final api = FakeApi(signedIn: true);
  final server = FakeChatServer(api);
  server.rows = <Map<String, dynamic>>[
    row('dm1', title: 'سارة', lastBody: 'كيفك؟', at: '2026-12-12T08:00:00.000Z'),
    <String, dynamic>{...row('s1', kind: 'SPACE', title: 'المبيعات', lastBody: 'إعلان'), 'topicChips': <Object>[], 'topicCount': 2},
  ];
  server.messages['dm1'] = longChat();
  server.header('dm1');
  server.messages['t1'] = <Map<String, dynamic>>[msg('t-m1', body: 'إعلان')];
  server.header('t1', kind: 'TOPIC', title: 'إعلانات');
  server.spaceTopics['s1'] = <String, dynamic>{
    'space': <String, dynamic>{'id': 's1', 'name': 'المبيعات', 'emoji': '💼', 'canModerate': false, 'canCreateTopic': false},
    'rows': <Object>[row('t1', kind: 'TOPIC', title: 'إعلانات', spaceId: 's1', lastBody: 'إعلان')],
  };
  server.messages['dm-u9'] = <Map<String, dynamic>>[];
  server.header('dm-u9', title: 'ليلى');
  setUp?.call(server);
  final r = rig(api: api);
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
  return (api: api, server: server);
}

Future<void> typeSearch(WidgetTester tester, String text) async {
  await tester.tap(find.byKey(const Key('chat-search-toggle')));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('chat-search')), text);
  await tester.pump();
  // the site is asked after a short wait (the person is still typing)
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pumpAndSettle();
}

void main() {
  group('a space is a forum', () {
    testWidgets('a space row opens its topics; a topic opens its chat', (tester) async {
      await openApp(tester);
      await tester.tap(find.byKey(const ValueKey<String>('s1')));
      await tester.pumpAndSettle();
      expect(find.text('💼 المبيعات'), findsOneWidget);
      expect(find.byKey(const Key('space-topics')), findsOneWidget);
      expectBackArrow(tester, 'space-back');
      await tester.tap(find.byKey(const ValueKey<String>('t1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('conv-back')), findsOneWidget);
      expect(find.textContaining('إعلان', findRichText: true), findsWidgets);
    });

    testWidgets('a space that cannot be loaded says so, and retrying loads it', (tester) async {
      final s = await openApp(tester, setUp: (s) => s.spaceTopics.clear());
      await tester.tap(find.byKey(const ValueKey<String>('s1')));
      await tester.pumpAndSettle();
      expect(find.text(tr('chath.load_failed')), findsOneWidget);
      s.server.spaceTopics['s1'] = <String, dynamic>{'space': <String, dynamic>{'id': 's1', 'name': 'المبيعات'}, 'rows': <Object>[]};
      await tester.tap(find.byKey(const Key('space-retry')));
      await tester.pumpAndSettle();
      expect(find.text(tr('chath.no_topics')), findsOneWidget);
    });
  });

  group('the list search', () {
    testWidgets('the phone\'s own rows answer at once; the site\'s chats, people and messages come under them; a message opens the conversation AT that message', (tester) async {
      final s = await openApp(tester, setUp: (s) {
        s.searchAnswer = <String, dynamic>{
          'chats': <Object>[<String, dynamic>{'id': 'dm1', 'kind': 'DM', 'title': 'سارة', 'emoji': null, 'context': null}, <String, dynamic>{'id': 't1', 'kind': 'TOPIC', 'title': 'إعلانات', 'emoji': '📢', 'context': 'المبيعات'}],
          'people': <Object>[<String, dynamic>{'id': 'u9', 'name': 'ليلى', 'jobTitle': 'مصممة', 'dmId': null}],
          'messages': <Object>[<String, dynamic>{'id': 'm5', 'conversationId': 'dm1', 'conversationTitle': 'سارة', 'authorName': 'سارة', 'at': '2026-12-10T08:05:00.000Z', 'snippet': 'رسالة رقم 5'}],
        };
      });
      await tester.tap(find.byKey(const Key('chat-search-toggle')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('chat-search')), 'سارة');
      await tester.pump();
      expect(find.byKey(const ValueKey<String>('dm1')), findsOneWidget, reason: 'the phone filters at once, before the site answers');
      expect(find.byKey(const Key('search-loading')), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(s.server.told['GET /api/search'], <String, String>{'scope': 'chat', 'q': 'سارة'});
      expect(find.text(tr('chatls.chats')), findsOneWidget);
      expect(find.byKey(const Key('hit-chat-dm1')), findsNothing, reason: 'a chat the list already shows is not repeated');
      expect(find.byKey(const Key('hit-chat-t1')), findsOneWidget);
      expect(find.byKey(const Key('hit-person-u9')), findsOneWidget);
      await tester.tap(find.byKey(const Key('hit-message-m5')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('conv-back')), findsOneWidget);
      expect(s.server.lastQuery['around'], 'm5', reason: 'the conversation opened around the found message');
      expect(find.byKey(const Key('bubble-m5')), findsOneWidget);
    });

    testWidgets('a person with no private chat yet: one tap makes it and opens it', (tester) async {
      final s = await openApp(tester, setUp: (s) => s.searchAnswer = <String, dynamic>{
            'chats': <Object>[],
            'people': <Object>[<String, dynamic>{'id': 'u9', 'name': 'ليلى', 'dmId': null}],
            'messages': <Object>[],
          });
      await typeSearch(tester, 'ليلى');
      expect(find.byKey(const ValueKey<String>('dm1')), findsNothing);
      await tester.tap(find.byKey(const Key('hit-person-u9')));
      await tester.pumpAndSettle();
      expect(s.server.told['POST /api/chat/conversations'], <String, Object?>{'kind': 'DM', 'userId': 'u9'});
      expect(find.byKey(const Key('conv-back')), findsOneWidget);
    });

    testWidgets('a person whose private chat cannot be made: the list says so, replacing a toast already on screen at once (step 7h)', (tester) async {
      await openApp(tester, setUp: (s) {
        s.searchAnswer = <String, dynamic>{
          'chats': <Object>[],
          'people': <Object>[<String, dynamic>{'id': 'u9', 'name': 'ليلى', 'dmId': null}],
          'messages': <Object>[],
        };
        s.dmRefusal = failureOf(403, '{"error":"forbidden"}');
      });
      toast(tester.element(find.byType(ChatListScreen)), 'older');
      await tester.pumpAndSettle();
      await typeSearch(tester, 'ليلى');
      await tester.tap(find.byKey(const Key('hit-person-u9')));
      await tester.pumpAndSettle();
      expect(find.text('older'), findsNothing, reason: 'not queued behind it for its four seconds');
      expect(find.text(tr('chatls.person_failed')), findsOneWidget);
      expect(find.byKey(const Key('conv-back')), findsNothing, reason: 'no chat opened');
    });

    testWidgets('nothing found says so; a failing site says so and the phone\'s rows stay', (tester) async {
      final s = await openApp(tester, setUp: (s) => s.searchAnswer = <String, dynamic>{'chats': <Object>[], 'people': <Object>[], 'messages': <Object>[]});
      await typeSearch(tester, 'لا شيء');
      expect(find.byKey(const Key('search-none')), findsOneWidget);
      s.server.searchAnswer = null;
      await tester.enterText(find.byKey(const Key('chat-search')), 'سارة');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('search-failed')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('dm1')), findsOneWidget);
    });

    testWidgets('one letter is not sent to the site', (tester) async {
      final s = await openApp(tester);
      await typeSearch(tester, 'س');
      expect(s.server.told.containsKey('GET /api/search'), isFalse);
    });
  });

  group('search inside a conversation', () {
    Future<({FakeApi api, FakeChatServer server})> inDm(WidgetTester tester, {void Function(FakeChatServer s)? setUp}) async {
      final s = await openApp(tester, setUp: setUp);
      await tester.tap(find.byKey(const ValueKey<String>('dm1')));
      await tester.pumpAndSettle();
      return s;
    }

    testWidgets('typing asks the site; a hit closes the search and shows that message, far above, in its place', (tester) async {
      final s = await inDm(tester, setUp: (s) => s.conversationHits['dm1'] = <Map<String, dynamic>>[
            <String, dynamic>{'id': 'm7', 'conversationId': 'dm1', 'conversationTitle': 'سارة', 'authorName': 'سارة', 'at': '2026-12-10T08:07:00.000Z', 'snippet': 'رسالة رقم 7'},
          ]);
      expect(find.byKey(const Key('bubble-m7')), findsNothing);
      await openConversationSearch(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('composer-field')), findsNothing, reason: 'the composer steps aside while searching');
      // the search is the head, in the glass header's place, never a bar: the way out at the start, the field in a bordered box
      expect(find.byType(AppBar), findsNothing);
      expect(tester.widget(find.byKey(const Key('conv-search-close'))), isA<PillIcon>());
      expect(find.descendant(of: find.byKey(const Key('conv-search-pill')), matching: find.byKey(const Key('conv-search-field'))), findsOneWidget);
      await tester.enterText(find.byKey(const Key('conv-search-field')), 'رقم 7');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(s.server.told['GET search dm1'], <String, String>{'q': 'رقم 7'});
      await tester.tap(find.byKey(const Key('conv-hit-m7')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('conv-search-field')), findsNothing);
      expect(find.byKey(const Key('bubble-m7')), findsOneWidget);
      expect(find.byKey(const Key('to-newest')), findsOneWidget);
    });

    testWidgets('back while searching closes the search and stays in the conversation (it left the conversation)', (tester) async {
      await inDm(tester);
      await openConversationSearch(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('conv-search-field')), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('conv-search-field')), findsNothing, reason: 'the search is closed');
      expect(find.byKey(const Key('composer-field')), findsOneWidget, reason: 'and the person is still in the conversation, the composer back');
      // a second back leaves, as always
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('composer-field')), findsNothing);
    });

    testWidgets('no hits and a failing search each say so', (tester) async {
      final s = await inDm(tester, setUp: (s) => s.conversationHits['dm1'] = <Map<String, dynamic>>[]);
      await openConversationSearch(tester);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('conv-search-field')), 'غير موجود');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('conv-search-none')), findsOneWidget);
      s.server.conversationHits.remove('dm1');
      await tester.enterText(find.byKey(const Key('conv-search-field')), 'شيء آخر');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('conv-search-failed')), findsOneWidget);
      await tester.tap(find.byKey(const Key('conv-search-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('composer-field')), findsOneWidget);
    });

    testWidgets('the last hits end above the phone\'s own bar (three buttons, 48 high), never under it (the independent review of 7f)', (tester) async {
      await inDm(tester, setUp: (s) => s.conversationHits['dm1'] = <Map<String, dynamic>>[
            for (var i = 0; i < 30; i++)
              <String, dynamic>{'id': 'h$i', 'conversationId': 'dm1', 'conversationTitle': 'سارة', 'authorName': 'سارة', 'at': '2026-12-10T08:${i.toString().padLeft(2, '0')}:00.000Z', 'snippet': 'الطلبية رقم $i'},
          ]);
      final dpr = tester.view.devicePixelRatio;
      tester.view.padding = FakeViewPadding(bottom: 48 * dpr);
      tester.view.viewPadding = FakeViewPadding(bottom: 48 * dpr);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewPadding);
      await openConversationSearch(tester);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('conv-search-field')), 'الطلبية');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      await tester.drag(find.byKey(const Key('conv-search-hits')), const Offset(0, -20000));
      await tester.pumpAndSettle();
      final screen = tester.view.physicalSize.height / dpr;
      expect(tester.getRect(find.byKey(const Key('conv-hit-h29'))).bottom, lessThanOrEqualTo(screen - 48), reason: 'the last hit stands above the phone\'s bar');
    });

    testWidgets('at twice the letters the field stands whole in its pill, which grows with it (the independent review of 7f)', (tester) async {
      await inDm(tester);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      await openConversationSearch(tester);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'nothing spills');
      final field = tester.renderObject<RenderBox>(find.byKey(const Key('conv-search-field')));
      expect(field.size.height, greaterThanOrEqualTo(field.getMinIntrinsicHeight(field.size.width) - 0.01), reason: 'the field is not squeezed into 44');
      final pill = tester.getRect(find.byKey(const Key('conv-search-pill')));
      final box = tester.getRect(find.byKey(const Key('conv-search-field')));
      expect(pill.top <= box.top && box.bottom <= pill.bottom, isTrue, reason: 'the pill holds the whole field');
      expect(pill.height, greaterThan(GlassSpec.button), reason: 'taller than 44 at twice the letters');
    });
  });
}
