import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';
import 'package:zaki_workspace/src/work/work_text.dart';

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';

Map<String, dynamic> entry(String slug, String title, {String summary = 'شرح قصير', String text = '', List<String> keywords = const <String>[]}) => <String, dynamic>{'slug': slug, 'title': title, 'summary': summary, 'text': text, 'keywords': keywords, 'badge': false};

Map<String, dynamic> articleJson(String slug, String title, {Map<String, dynamic>? prev, Map<String, dynamic>? next, Map<String, dynamic>? cta}) => <String, dynamic>{
      'article': <String, dynamic>{
        'slug': slug,
        'title': title,
        'summary': 'ملخّص المقال',
        'audience': 'everyone',
        'blocks': <Object>[
          <String, dynamic>{'type': 'h', 'text': 'العنوان الفرعي'},
          <String, dynamic>{'type': 'p', 'text': 'فقرة عادية.'},
          <String, dynamic>{'type': 'steps', 'title': 'الخطوات', 'items': <String>['افتح الصفحة', 'اضغط الزر']},
          <String, dynamic>{'type': 'list', 'items': <String>['بند أول']},
          <String, dynamic>{'type': 'tip', 'text': 'نصيحة مفيدة'},
          <String, dynamic>{'type': 'warn', 'text': 'انتبه من هذا', 'fix': 'وهذا هو الحل'},
        ],
        'cta': cta,
        'art': null,
      },
      'prev': prev,
      'next': next,
    };

class FakeGuideServer {
  FakeGuideServer(this.api) {
    final nextServer = api.server;
    api.server = (method, path, query, body) async {
      if (path == '/api/guide') {
        calls.add(path);
        return Ok(<String, dynamic>{'articles': articles});
      }
      if (path.startsWith('/api/guide/')) {
        calls.add(path);
        final slug = path.split('/').last;
        final a = full[slug];
        if (a == null) return Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found","message":"guide.not_found"}'));
        return Ok(a);
      }
      if (nextServer == null) return Err<Map<String, dynamic>>(offlineFailure('appshell.net.offline'));
      return nextServer(method, path, query, body);
    };
  }

  final FakeApi api;
  final List<String> calls = <String>[];
  List<Map<String, dynamic>> articles = <Map<String, dynamic>>[entry('tasks', 'المهام', text: 'كيف تضيف مهمة', keywords: <String>['مهمة']), entry('themes', 'الثيم', summary: 'غيّر شكل التطبيق')];
  Map<String, Map<String, dynamic>> full = <String, Map<String, dynamic>>{
    'tasks': articleJson('tasks', 'المهام', next: <String, dynamic>{'slug': 'themes', 'title': 'الثيم'}, cta: <String, dynamic>{'href': '/tickets', 'label': 'افتح التذاكر'}),
    'themes': articleJson('themes', 'الثيم', prev: <String, dynamic>{'slug': 'tasks', 'title': 'المهام'}),
  };
}

Future<({FakeApi api, FakeGuideServer server})> openApp(WidgetTester tester) async {
  final api = FakeApi(signedIn: true);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  final server = FakeGuideServer(api);
  final r = rig(api: api);
  tester.view.physicalSize = const Size(800, 4400);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
  return (api: api, server: server);
}

Future<void> tapKey(WidgetTester tester, String key) async {
  if (key.startsWith('home-') && find.byKey(Key(key)).evaluate().isEmpty) {
    await tester.scrollUntilVisible(find.byKey(Key(key)), 300, scrollable: find.descendant(of: find.byType(ListView).first, matching: find.byType(Scrollable)).first);
  }
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

Future<void> openGuide(WidgetTester tester) async {
  await tapKey(tester, 'nav-me');
  await tapKey(tester, 'home-guide');
}

void main() {
  test('the site\'s guide links open on the phone', () {
    expect(appRouteOf('/guide'), '/guide');
    expect(appRouteOf('/guide/tasks'), '/guide/tasks');
  });

  group('«الدليل»', () {
    testWidgets('the articles the site offers, searchable by title, text and keyword', (tester) async {
      await openApp(tester);
      await openGuide(tester);
      expect(find.byKey(const Key('guide-tasks')), findsOneWidget);
      expect(find.byKey(const Key('guide-themes')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('filter-search-guide')), 'مهمه');
      await tester.pump();
      expect(find.byKey(const Key('guide-tasks')), findsOneWidget, reason: 'a keyword, spelled loosely');
      expect(find.byKey(const Key('guide-themes')), findsNothing);
      await tester.enterText(find.byKey(const Key('filter-search-guide')), 'لا شي هيك');
      await tester.pump();
      expect(find.text(tr('appshell.filter.none')), findsOneWidget);
    });

    testWidgets('an article draws its blocks, the warning with its fix, and moves to the next one', (tester) async {
      await openApp(tester);
      await openGuide(tester);
      await tapKey(tester, 'guide-tasks');
      expect(find.text('العنوان الفرعي'), findsOneWidget);
      expect(find.text('1. افتح الصفحة'), findsOneWidget);
      expect(find.text('2. اضغط الزر'), findsOneWidget);
      expect(find.text('• بند أول'), findsOneWidget);
      expect(find.text('نصيحة مفيدة'), findsOneWidget);
      expect(find.textContaining('⚠️ انتبه من هذا'), findsOneWidget);
      expect(find.textContaining('🔧 وهذا هو الحل'), findsOneWidget);
      expect(find.byKey(const Key('guide-cta')), findsOneWidget);
      await tapKey(tester, 'guide-next');
      expect(find.byKey(const Key('guide-prev')), findsOneWidget);
      expect(find.text('الثيم'), findsWidgets);
    });

    testWidgets('an article above the person\'s level is «not found», as on the site', (tester) async {
      final app = await openApp(tester);
      app.server.articles = <Map<String, dynamic>>[entry('secret', 'سري')];
      await openGuide(tester);
      await tapKey(tester, 'guide-secret');
      expect(find.text(tr('guide.not_found')), findsOneWidget);
    });
  });
}
