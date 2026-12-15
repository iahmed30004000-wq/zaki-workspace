import 'dart:async';
import 'dart:ui' show SemanticsAction;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';
import 'package:zaki_workspace/src/net/models.dart' show Me;
import 'package:zaki_workspace/src/shell/palette.dart';
import 'package:zaki_workspace/src/shell/router.dart' show homePathProvider;
import 'package:zaki_workspace/src/shell/top_bar.dart' show themeToggleTarget;
import 'package:zaki_workspace/src/watch/ui/watch_screen.dart' show WatchScreen;

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';
import 'support/work_fixtures.dart';

/// The bar over every place — the site's phone top bar: the mark, the space, «ليل / نهار», «؟», the bell, the gold «جديد», the avatar, and
/// «وين بدك تروح؟» under them — and the app opening on «اليوم» as the site does.
void main() {
  late FakeApi api;
  final theme = <String>[];
  final searches = <String>[];
  // a test may hold an answer back: the question's text → when to answer
  final held = <String, Completer<void>>{};

  // the places the site offers the person (`GET /api/me/places`): null = no such door (an older server)
  List<String>? offered;

  Future<void> open(WidgetTester tester, {Size size = const Size(392, 850), String? meTheme, void Function(FakeWorkServer w)? setUp}) async {
    api = FakeApi(signedIn: true);
    if (meTheme != null) api.meNow = Me(id: 'u1', name: 'أحمد', username: 'ahmad', theme: meTheme);
    final chat = FakeChatServer(api);
    chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة', unread: 2)];
    final work = FakeWorkServer(api);
    setUp?.call(work);
    final inner = api.server!;
    theme.clear();
    searches.clear();
    held.clear();
    api.server = (method, path, query, body) async {
      if (path == '/api/workspaces') {
        return Ok(<String, dynamic>{
          'currentSpaceId': 's1',
          'organizations': <Object>[
            <String, dynamic>{
              'id': 'o1',
              'workspaces': <Object>[<String, dynamic>{'id': 's1', 'name': 'المبيعات'}],
            },
          ],
        });
      }
      if (path == '/api/me/places') {
        final o = offered;
        if (o == null) return Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found"}'));
        return Ok(<String, dynamic>{'places': <Object>[for (final k in o) <String, dynamic>{'key': k, 'href': '/$k'}]});
      }
      if (path == '/api/me/theme') {
        theme.add((body! as Map)['theme'] as String);
        return Ok(<String, dynamic>{'ok': true});
      }
      if (path == '/api/search') {
        final q = query['q'] ?? '';
        searches.add(q);
        final wait = held[q];
        if (wait != null) await wait.future;
        return Ok(<String, dynamic>{
          'tasks': <Object>[
            <String, dynamic>{'id': 't9', 'key': 'ZD-9', 'title': held.isEmpty ? 'جهّز العرض' : 'نتيجة $q', 'projectName': 'المبيعات'},
          ],
        });
      }
      return inner(method, path, query, body);
    };
    final r = rig(api: api, home: '/today');
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
    await tester.pumpAndSettle();
  }

  testWidgets('a place the site does not offer the person is not in the bar; «المزيد» stays; with no answer all six are drawn', (tester) async {
    offered = <String>['today', 'chat', 'work'];
    await open(tester);
    for (final k in <String>['today', 'chat', 'tasks']) {
      expect(find.byKey(Key('nav-$k')), findsOneWidget, reason: k);
    }
    expect(find.byKey(const Key('nav-files')), findsNothing);
    expect(find.byKey(const Key('nav-watch')), findsNothing);
    expect(find.byKey(const Key('nav-me')), findsOneWidget, reason: '«المزيد» is always there');
    await tester.tap(find.byKey(const Key('nav-tasks')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('nav-bar')), findsOneWidget);
  });

  testWidgets('with no such door (an older server) the bar draws all six places', (tester) async {
    offered = null;
    await open(tester);
    for (final k in <String>['today', 'chat', 'tasks', 'files', 'watch', 'me']) {
      expect(find.byKey(Key('nav-$k')), findsOneWidget, reason: k);
    }
  });

  testWidgets('the app opens on «اليوم», the site\'s first place, with the bar over it', (tester) async {
    await open(tester);
    expect(find.byKey(const Key('today-greeting')), findsOneWidget);
    expect(find.byKey(const Key('top-bar')), findsOneWidget);
    expect(find.byKey(const Key('nav-bar')), findsOneWidget);
  });

  testWidgets('the bar: the mark, the space\'s name, then «ليل / نهار», «؟», the bell, the gold «جديد» and the avatar, 44 targets, the search under them', (tester) async {
    await open(tester);
    expect(find.byKey(const Key('top-space')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('top-space'))).data, 'المبيعات');
    final order = <String>['top-mark', 'top-theme', 'top-help', 'top-bell', 'top-new', 'top-avatar'];
    var last = double.infinity;
    for (final k in order) {
      final r = tester.getRect(find.byKey(Key(k)));
      expect(r.height, greaterThanOrEqualTo(44), reason: '$k is a 44 target');
      expect(r.center.dx, lessThan(last), reason: '$k stands on the left of the one before it (the first is on the right in Arabic)');
      last = r.center.dx;
    }
    final bar = tester.getRect(find.byKey(const Key('top-bar')));
    expect(bar.left, 0);
    expect(bar.width, 392);
    final search = tester.getRect(find.byKey(const Key('top-search')));
    expect(search.height, 44);
    expect(search.top, greaterThan(tester.getRect(find.byKey(const Key('top-avatar'))).bottom - 1), reason: 'the search has a line of its own');
    expect(find.text(tr('pal.open')), findsOneWidget);
  });

  testWidgets('the space\'s name is dropped under 380 wide (as the site drops it); the targets still fit', (tester) async {
    await open(tester, size: const Size(360, 780));
    expect(find.byKey(const Key('top-space')), findsNothing);
    expect(tester.takeException(), isNull);
    for (final k in <String>['top-mark', 'top-theme', 'top-help', 'top-bell', 'top-new', 'top-avatar']) {
      expect(tester.getRect(find.byKey(Key(k))).left, greaterThanOrEqualTo(0), reason: k);
      expect(tester.getRect(find.byKey(Key(k))).right, lessThanOrEqualTo(360), reason: k);
    }
  });

  testWidgets('«ليل / نهار» saves the other theme for the person and the phone follows it at once', (tester) async {
    await open(tester, meTheme: 'night');
    expect(find.byKey(const Key('top-theme')), findsOneWidget);
    await tester.tap(find.byKey(const Key('top-theme')));
    await tester.pumpAndSettle();
    expect(theme, <String>['day']);
    await tester.tap(find.byKey(const Key('top-theme')));
    await tester.pumpAndSettle();
    expect(theme, <String>['day', 'night']);
  });

  testWidgets('the bell opens the notifications, «؟» the guide, the avatar the account — each over the places; the mark brings the day back', (tester) async {
    await open(tester);
    for (final k in <String>['top-bell', 'top-help', 'top-avatar']) {
      await tester.tap(find.byKey(Key(k)));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('top-bar')), findsNothing, reason: '$k: a page over the places covers the bar');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('top-bar')), findsOneWidget, reason: '$k: and the way back shows it again');
    }
    await tester.tap(find.byKey(const Key('nav-chat')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('today-greeting')), findsNothing);
    await tester.tap(find.byKey(const Key('top-mark')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('today-greeting')), findsOneWidget);
  });

  testWidgets('«جديد» offers what the app has a place for, in the site\'s order; «مهمة» only while the day offers the quick add', (tester) async {
    await open(tester, setUp: (w) => w.today = todayJson(quickAdd: quickAddJson()));
    await tester.tap(find.byKey(const Key('top-new')));
    await tester.pumpAndSettle();
    expect(find.text(tr('shell.new.title')), findsOneWidget);
    for (final k in <String>['new-project', 'new-file', 'new-document', 'new-message', 'new-watch']) {
      expect(find.byKey(Key(k)), findsOneWidget, reason: k);
    }
    // the day offers the quick add: «مهمة» is there; a day that does not offer it has no «مهمة»
    expect(find.byKey(const Key('new-task')), findsOneWidget);
    await tester.tap(find.byKey(const Key('new-task')));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsWidgets, reason: 'the quick add opens');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('top-new')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('new-watch')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('top-bar')), findsOneWidget);
  });

  testWidgets('«جديد» without the quick add: no «مهمة»', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('top-new')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('new-task')), findsNothing);
    expect(find.byKey(const Key('new-message')), findsOneWidget);
  });

  testWidgets('the search: places and pages by name at once; from two letters what the site\'s search finds; a tap opens it', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('top-search')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('palette-field')), findsOneWidget);
    expect(find.text(tr('nav.place.library')), findsWidgets, reason: 'the places are there before a letter is typed');
    await tester.enterText(find.byKey(const Key('palette-field')), tr('notif.title').substring(0, 3));
    await tester.pump();
    expect(searches, isEmpty, reason: 'one or two letters wait for the pause before asking the site');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(searches.length, 1);
    expect(find.text('جهّز العرض'), findsOneWidget);
    expect(find.text('ZD-9 · المبيعات'), findsOneWidget);
    await tester.tap(find.text('جهّز العرض'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('palette-field')), findsNothing);
    expect(api.calls, contains('GET /api/search'));
  });

  testWidgets('the controls answer a double tap of the screen reader, not only a finger', (tester) async {
    await open(tester);
    for (final k in <String>['top-mark', 'top-help', 'top-bell', 'top-new', 'top-avatar', 'top-search', 'top-theme']) {
      expect(tester.getSemantics(find.byKey(Key(k))).getSemanticsData().hasAction(SemanticsAction.tap), isTrue, reason: '$k can be tapped from the reader');
    }
  });

  testWidgets('the keyboard up: the bar steps out of the way and the place has the status bar\'s room again', (tester) async {
    await open(tester);
    tester.view.padding = const FakeViewPadding(top: 96);
    tester.view.viewPadding = const FakeViewPadding(top: 96);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('top-bar')), findsOneWidget);
    final under = tester.getRect(find.byKey(const Key('top-bar'))).bottom;
    expect(tester.getRect(find.byKey(const Key('today-greeting'))).top, greaterThanOrEqualTo(under), reason: 'the day starts under the bar');
    tester.view.viewInsets = const FakeViewPadding(bottom: 500);
    await tester.pumpAndSettle();
    addTearDown(tester.view.resetViewInsets);
    addTearDown(tester.view.resetPadding);
    expect(find.byKey(const Key('top-bar')), findsNothing, reason: 'away');
    expect(tester.getRect(find.byKey(const Key('today-greeting'))).top, greaterThanOrEqualTo(48), reason: 'the place clears the status bar itself');
  });

  testWidgets('a tap on a place of the palette opens it', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('top-search')));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(ListTile), matching: find.text(tr('nav.place.watch'))).first);
    await tester.pumpAndSettle();
    expect(find.byType(WatchScreen), findsOneWidget);
    expect(find.byKey(const Key('top-bar')), findsOneWidget, reason: 'a place of the bar keeps the bar');
  });

  testWidgets('an answer for an older question never shows under the newer one', (tester) async {
    await open(tester);
    held['abc'] = Completer<void>();
    held['abcd'] = Completer<void>();
    await tester.tap(find.byKey(const Key('top-search')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('palette-field')), 'abc');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byKey(const Key('palette-field')), 'abcd');
    held['abc']!.complete();
    await tester.pump();
    expect(find.text('نتيجة abc'), findsNothing, reason: 'the old answer is dropped');
    await tester.pump(const Duration(milliseconds: 400));
    held['abcd']!.complete();
    await tester.pumpAndSettle();
    expect(find.text('نتيجة abcd'), findsOneWidget);
    expect(find.text('نتيجة abc'), findsNothing);
  });

  group('«ليل / نهار» (pure)', () {
    test('a dark theme goes to «نهار», the Telegram pair keeps to itself, «ليل» brings back the dark one the person last used', () {
      expect(themeToggleTarget('night', 'night'), 'day');
      expect(themeToggleTarget('blue-night', 'night'), 'day');
      expect(themeToggleTarget('tg-night', 'night'), 'tg-day');
      expect(themeToggleTarget('day', 'blue-night'), 'blue-night');
      expect(themeToggleTarget('sky', 'night'), 'night');
      expect(themeToggleTarget('tg-day', 'blue-night'), 'tg-night');
    });
  });

  test('the app lands on «اليوم» unless a test says otherwise', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(homePathProvider), '/today');
  });

  group('the palette\'s lines (pure)', () {
    test('every place and page by name; none twice; a word filters them', () {
      final all = paletteLocal('');
      final paths = all.map((r) => r.target.path).toList();
      expect(paths.toSet().length, paths.length);
      expect(paths.take(6), <String>['/today', '/', '/tasks', '/files', '/watch', '/me']);
      expect(all.where((r) => r.target.go).length, 6, reason: 'the places of the bar replace what is open, the pages open over it');
      final one = paletteLocal(tr('nav.place.library'));
      expect(one.map((r) => r.target.path), contains('/files'));
      expect(one.length, lessThan(all.length));
    });

    test('what the site found becomes lines that open the right page', () {
      final rows = paletteFound(<String, dynamic>{
        'tasks': <Object>[<String, dynamic>{'id': 't1', 'key': 'ZD-1', 'title': 'a', 'projectName': 'p'}],
        'projects': <Object>[<String, dynamic>{'id': 'p1', 'name': 'b', 'workspaceName': 'w'}],
        'messages': <Object>[<String, dynamic>{'id': 'm1', 'conversationId': 'c1', 'conversationTitle': 'ct', 'authorName': 'x', 'snippet': 's'}],
        'tickets': <Object>[<String, dynamic>{'id': 'k1', 'key': 'TK-1', 'title': 'd', 'status': 'OPEN'}],
        'customers': <Object>[<String, dynamic>{'id': 'u1', 'name': 'e', 'company': null}],
      });
      expect(rows.map((r) => r.target.path), <String>['/task/t1', '/project/p1', '/chat/c1?m=m1', '/ticket/k1', '/customer/u1']);
      expect(rows.every((r) => !r.target.go), isTrue);
      expect(paletteFound(const <String, dynamic>{}), isEmpty);
    });
  });
}
