import 'dart:async';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/chat/ui/chat_list_screen.dart' show ChatListScreen;
import 'package:zaki_workspace/src/chat/ui/conversation_screen.dart';
import 'package:zaki_workspace/src/filters/list_filter.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart' show failureOf, offlineFailure;
import 'package:zaki_workspace/src/net/models.dart' show Me;
import 'package:zaki_workspace/src/shell/nav_shell.dart' show navPlaces;
import 'package:zaki_workspace/src/store/kv_store.dart';
import 'package:zaki_workspace/src/theme/glass.dart';
import 'package:zaki_workspace/src/theme/glass_tabs.dart';
import 'package:zaki_workspace/src/theme/palettes.g.dart';
import 'package:zaki_workspace/src/work/work_state.dart';

import 'support/back_arrow.dart';
import 'support/chat_fixtures.dart';
import 'support/fakes.dart';
import 'support/scroll.dart';
import 'support/work_fixtures.dart';

class Rigged {
  Rigged(this.api, this.work, this.chat);
  final FakeApi api;
  final FakeWorkServer work;
  final FakeChatServer chat;
}

String inDays(int d) => DateTime.now().add(Duration(days: d)).toIso8601String();

Future<Rigged> openApp(WidgetTester tester, {void Function(FakeWorkServer w)? setUp, KvStore? kv, String? theme, Size size = const Size(800, 1600)}) async {
  final api = FakeApi(signedIn: true);
  // the person's theme on the site (`Me.theme`), as the tour sets it
  if (theme != null) api.meNow = Me(id: 'u1', name: 'أحمد', username: 'ahmad', theme: theme);
  final chat = FakeChatServer(api);
  // the chat list under the screens is only a backdrop here: its row is from a minute ago (the clock, never a date with or without a year),
  // so no test of this file changes with the day it runs on — the list writes the year of a date only when it is not this year
  final justNow = DateTime.now().subtract(const Duration(minutes: 1)).toUtc().toIso8601String();
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة', unread: 2, at: justNow)];
  chat.messages['dm1'] = <Map<String, dynamic>>[msg('m1', body: 'صباح الخير', at: '2026-12-12T07:00:00.000Z')];
  chat.header('dm1');
  final work = FakeWorkServer(api);
  setUp?.call(work);
  final r = rig(api: api, kv: kv);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
  return Rigged(api, work, chat);
}

Future<void> go(WidgetTester tester, String navKey) async {
  await tester.tap(find.byKey(Key(navKey)));
  await tester.pumpAndSettle();
}

Future<void> tapKey(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

Future<void> typeInto(WidgetTester tester, String key, String text) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.enterText(find.byKey(Key(key)), text);
  await tester.pump();
}

/// Opens one task from «مهامي» (the row), whatever the sheet is.
Future<Rigged> openTask(WidgetTester tester, {Map<String, dynamic>? sheet, void Function(FakeWorkServer w)? setUp}) async {
  final app = await openApp(tester, setUp: (w) {
    w.myWork['today'] = myWorkJson('today', <Map<String, dynamic>>[workRow('t1', 'جهّز العرض')]);
    w.sheets['t1'] = sheet ?? sheetJson('t1');
    setUp?.call(w);
  });
  await go(tester, 'nav-tasks');
  await tester.tap(find.byKey(const ValueKey<String>('mywork-t1')));
  await tester.pumpAndSettle();
  return app;
}

void main() {
  group('the bar at the bottom', () {
    testWidgets('four places: the chat first; the day and my tasks open from it; a conversation covers it', (tester) async {
      await openApp(tester);
      expect(find.byKey(const Key('nav-bar')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('nav-bar')), matching: find.text(tr('nav.place.chat'))), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('nav-chat')), matching: find.text('1')), findsOneWidget, reason: 'one chat has something unread: the badge says 1');
      await go(tester, 'nav-today');
      expect(find.byKey(const Key('today-greeting')), findsOneWidget);
      await go(tester, 'nav-tasks');
      expect(find.byKey(const Key('mywork-tabs')), findsOneWidget);
      await go(tester, 'nav-chat');
      await tester.tap(find.text('سارة'));
      await tester.pumpAndSettle();
      expect(find.byType(ConversationScreen), findsOneWidget);
      expect(find.byKey(const Key('nav-bar')), findsNothing, reason: 'a conversation is full screen');
    });

    testWidgets('the bar is the site\'s: a flat strip the width of the screen on the bottom edge, six places in the site\'s order, the place runs behind it', (tester) async {
      await openApp(tester);
      expect(find.byType(NavigationBar), findsNothing, reason: 'no Material strip');
      expect(find.descendant(of: find.byKey(const Key('nav-bar')), matching: find.byType(Glass)), findsNothing, reason: 'no glass: a flat strip');
      final bar = tester.getRect(find.byKey(const Key('nav-bar')));
      final screen = tester.getSize(find.byType(ZakiApp));
      expect(bar.left, 0);
      expect(bar.right, screen.width);
      expect(bar.bottom, screen.height);
      final names = <String>['nav-today', 'nav-chat', 'nav-tasks', 'nav-files', 'nav-watch', 'nav-me'];
      final xs = <double>[for (final k in names) tester.getRect(find.byKey(Key(k))).center.dx];
      for (var i = 1; i < xs.length; i++) {
        expect(xs[i], lessThan(xs[i - 1]), reason: 'اليوم · الدردشة · الشغل · المكتبة · نتفرّج سوا · الإدارة, the first on the right');
      }
      expect(<String>[for (final p in navPlaces) tr(p.label)], <String>['اليوم', 'الدردشة', 'الشغل', 'المكتبة', 'نتفرّج سوا', 'الإدارة']);
      // the place scrolls behind it: the shell lets its body run under the bar
      expect(tester.widget<Scaffold>(find.ancestor(of: find.byKey(const Key('nav-bar')), matching: find.byType(Scaffold)).first).extendBody, isTrue);
    });

    testWidgets('the chosen place is the icon in a pill of the accent at 15% with the accent on it — never the gold; the others are quiet', (tester) async {
      await openApp(tester);
      final c = themeOf(defaultThemeKey).colors;
      final chosen = selectionOn(c, c.surface1);
      expect(chosen.ink, c.accent);
      Icon iconOf(String key) => tester.widget<Icon>(find.descendant(of: find.byKey(Key(key)), matching: find.byType(Icon)));
      Text nameOf(String key) => tester.widget<Text>(find.descendant(of: find.byKey(Key(key)), matching: find.text(tr(key == 'nav-chat' ? 'nav.place.chat' : 'nav.place.today'))));
      Color? fillOf(String key) => (tester.widget<Ink>(find.descendant(of: find.byKey(Key(key)), matching: find.byType(Ink))).decoration as ShapeDecoration?)?.color;
      expect(iconOf('nav-chat').color, c.accent);
      expect(nameOf('nav-chat').style!.color, c.fg, reason: 'the site: the chosen name is the text colour, semibold');
      expect(fillOf('nav-chat'), chosen.fill);
      expect(iconOf('nav-today').color, c.fgMuted);
      expect(nameOf('nav-today').style!.color, c.fgMuted);
      expect(fillOf('nav-today'), isNull, reason: 'the others have no pill');
      expect(tester.getSemantics(find.byKey(const Key('nav-chat'))), matchesSemantics(label: tr('nav.place.chat'), value: '1', isButton: true, isSelected: true, hasSelectedState: true, hasTapAction: true));
      await go(tester, 'nav-today');
      expect(iconOf('nav-today').color, c.accent);
      expect(fillOf('nav-today'), chosen.fill);
      expect(iconOf('nav-chat').color, c.fgMuted);
    });

    testWidgets('a sheet of the places is never under the bar: it opens over the whole app, measured against the screen, and the bar is back after', (tester) async {
      final app = await openApp(tester, setUp: (w) => w.myWork['today'] = myWorkJson('today', <Map<String, dynamic>>[workRow('t1', 'جهّز العرض')]));
      final bar = find.byKey(const Key('nav-bar'));
      final room = tester.getRect(bar);
      Rect place(String key) => tester.getRect(find.byKey(Key(key)));
      final chatRow = place('nav-chat');

      // the chat list's «رسالة جديدة»
      await tester.tap(find.byKey(const Key('new-chat')));
      await tester.pumpAndSettle();
      expect(bar.hitTestable(), findsNothing, reason: 'the bar does not catch the taps meant for the sheet');
      // the review of step 7a: on the places' own navigator a sheet was measured against the bar it hid, and kept its room as an empty band at its foot
      // (read on the sheet itself: inside it a SafeArea has already taken the padding it was given)
      expect(MediaQuery.paddingOf(tester.element(find.byType(BottomSheet))).bottom, 0, reason: 'no room of the bar inside the sheet');
      expect(tester.getRect(bar), room, reason: 'nothing behind the sheet moves');
      await tester.tapAt(const Offset(200, 20));
      await tester.pumpAndSettle();
      expect(bar.hitTestable(), findsOneWidget, reason: 'the sheet is gone: the bar is back');
      expect(place('nav-chat'), chatRow);

      // the filter of «مهامي»
      await go(tester, 'nav-tasks');
      await tapKey(tester, 'filter-button-tasks');
      expect(bar.hitTestable(), findsNothing);
      expect(MediaQuery.paddingOf(tester.element(find.byType(BottomSheet))).bottom, 0, reason: 'no room of the bar inside the sheet');
      await tester.tapAt(const Offset(200, 20));
      await tester.pumpAndSettle();
      expect(bar.hitTestable(), findsOneWidget);
      expect(app.api.calls, contains('GET /api/my-work'), reason: 'the filter came from the screen that was read');
    });

    testWidgets('a popup that still opens on the places\' own navigator (a menu, a dialog): the bar and the place\'s round button step aside, keep their room, and come back', (tester) async {
      await openApp(tester);
      final bar = find.byKey(const Key('nav-bar'));
      final room = tester.getRect(bar);
      // «جديد» stands in the bar's frame now (step 7h), above the places' navigator: it steps aside with the bar
      final fab = find.byKey(const Key('new-chat'));
      final fabRoom = tester.getRect(fab);
      unawaited(showDialog<void>(context: tester.element(find.byType(ChatListScreen)), useRootNavigator: false, builder: (_) => const AlertDialog(content: SizedBox(key: Key('places-popup'), height: 40))));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('places-popup')), findsOneWidget);
      expect(bar.hitTestable(), findsNothing);
      expect(tester.widget<Visibility>(find.byKey(const Key('nav-bar-room'))).visible, isFalse, reason: 'not drawn over the popup');
      expect(tester.getRect(bar), room, reason: 'its room is kept: nothing behind moves');
      expect(fab.hitTestable(), findsNothing, reason: 'the round button does not catch the taps meant for the popup');
      expect(tester.widget<Visibility>(find.byKey(const Key('place-button-room'))).visible, isFalse, reason: 'nor is it drawn over it');
      expect(tester.getRect(fab), fabRoom, reason: 'its room is kept: a toast does not move');
      // the barrier of a popup on the places' navigator covers the place only (the bar over it steps aside too): the tap is on the place's own edge
      expect(tester.widget<Visibility>(find.byKey(const Key('top-bar-room'))).visible, isFalse, reason: 'the bar over the places steps aside with the others');
      await tester.tapAt(const Offset(10, 400));
      await tester.pumpAndSettle();
      expect(tester.widget<Visibility>(find.byKey(const Key('nav-bar-room'))).visible, isTrue);
      expect(tester.widget<Visibility>(find.byKey(const Key('top-bar-room'))).visible, isTrue);
      expect(bar.hitTestable(), findsOneWidget);
      expect(fab.hitTestable(), findsOneWidget);
    });

    testWidgets('more than nine chats waiting: the chat says «9+», as the Kotlin app', (tester) async {
      final api = FakeApi(signedIn: true);
      final chat = FakeChatServer(api);
      chat.rows = <Map<String, dynamic>>[for (var i = 0; i < 12; i++) row('dm$i', title: 'شخص $i', unread: 1)];
      final r = rig(api: api);
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byKey(const Key('nav-chat')), matching: find.text('9+')), findsOneWidget);
    });

    testWidgets('the last line of «المزيد» and of the day can scroll above the bar, never stay under it', (tester) async {
      await openApp(tester, setUp: (w) => w.today = todayJson(today: <Map<String, dynamic>>[for (var i = 0; i < 14; i++) todayTask('t$i', 'مهمة $i')]));
      final bar = tester.getRect(find.byKey(const Key('nav-bar')));
      await go(tester, 'nav-today');
      await scrollToEnd(tester, find.byKey(const Key('today-list')));
      expect(tester.getRect(find.byKey(const Key('today-task-t13'))).bottom, lessThanOrEqualTo(bar.top), reason: 'the end of the day clears the bar');
      await go(tester, 'nav-me');
      await scrollToEnd(tester, find.byType(ListView));
      expect(tester.getRect(find.byKey(const Key('sign-out'))).bottom, lessThanOrEqualTo(bar.top), reason: 'the end of «المزيد» clears the bar');
    });
  });

  group('«اليوم»', () {
    testWidgets('greeting, the next task, the progress and the three groups', (tester) async {
      final app = await openApp(tester, setUp: (w) {
        w.today = todayJson(
          overdue: <Map<String, dynamic>>[todayTask('a', 'سدّد الفاتورة', due: 'متأخرة يومين', priority: 'URGENT')],
          today: <Map<String, dynamic>>[todayTask('b', 'اتصل بالمورّد')],
          later: <Map<String, dynamic>>[todayTask('c', 'جرد المخزن', due: 'بعد 3 أيام')],
          doneToday: 2,
        );
      });
      await go(tester, 'nav-today');
      expect(find.text(tr('today.greeting.morning', <String, Object?>{'name': 'أحمد'})), findsOneWidget);
      expect(find.text('السبت 12 كانون الأول · المبيعات'), findsOneWidget);
      expect(find.byKey(const Key('today-mission')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('today-mission')), matching: find.text('سدّد الفاتورة')), findsOneWidget, reason: 'the late one is the next');
      expect(find.text(tr('today.tasks.progress', <String, Object?>{'done': 2, 'total': 4})), findsOneWidget);
      expect(find.byKey(const Key('today-task-a')), findsOneWidget);
      expect(find.text('متأخرة يومين'), findsOneWidget, reason: 'the site\'s own words for the day');
      await tester.dragUntilVisible(find.byKey(const Key('today-task-c')), find.byKey(const Key('today-list')), const Offset(0, -300));
      expect(find.byKey(const Key('today-task-b')), findsOneWidget);
      expect(find.byKey(const Key('today-task-c')), findsOneWidget);
      expect(app.api.calls, contains('GET /api/today'));
    });

    testWidgets('the owner sees the company\'s numbers and who is online; a missing rate is «—», never 0', (tester) async {
      await openApp(tester, setUp: (w) {
        w.companyHome = <String, dynamic>{
          'kpis': <String, dynamic>{'doneToday': 5, 'overdue': 3, 'open': 40, 'onTimeRate': null, 'activeToday': 4, 'staff': 9},
        };
        w.presence = <String, dynamic>{'people': <Object>[], 'onlineCount': 2, 'total': 9};
      });
      await go(tester, 'nav-today');
      expect(find.byKey(const Key('today-company')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('company-overdue')), matching: find.text('3')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('company-done')), matching: find.text('5')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('company-ontime')), matching: find.text('—')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('company-active')), matching: find.text(tr('cp.kpi.active_value', <String, Object?>{'n': 4, 'total': 9}))), findsOneWidget);
      expect(find.text(tr('shell.dock.online.two')), findsOneWidget);
    });

    testWidgets('anybody else gets neither the numbers (the site says «not found») nor a line for nobody online', (tester) async {
      await openApp(tester, setUp: (w) => w.presence = <String, dynamic>{'people': <Object>[], 'onlineCount': 0, 'total': 3});
      await go(tester, 'nav-today');
      expect(find.byKey(const Key('today-greeting')), findsOneWidget);
      expect(find.byKey(const Key('today-company')), findsNothing);
      expect(find.byKey(const Key('today-presence')), findsNothing);
    });

    testWidgets('«المهمّة الجاية» in «ليل»: the dusk scene across the top, everything read or pressed on one glass panel over its foot', (tester) async {
      final app = await openApp(tester, setUp: (w) {
        w.today = todayJson(overdue: <Map<String, dynamic>>[todayTask('a', 'سدّد الفاتورة', due: 'متأخرة يومين', priority: 'URGENT')], today: <Map<String, dynamic>>[todayTask('b', 'اتصل بالمورّد')]);
        w.sheets['a'] = sheetJson('a');
      });
      await go(tester, 'nav-today');
      final t = themeOf(defaultThemeKey);
      final c = t.colors;
      expect(t.dusk, isTrue, reason: 'the default theme is «ليل»');
      final card = find.byKey(const Key('today-mission'));
      final scene = find.descendant(of: card, matching: find.byKey(const Key('mission-scene')));
      final panel = find.descendant(of: card, matching: find.byKey(const Key('mission-panel')));
      expect(scene, findsOneWidget);
      expect(((tester.widget<Image>(scene)).image as AssetImage).assetName, 'assets/brand/dusk.png');
      expect(tester.widget<Glass>(panel), isA<Glass>());
      final box = tester.getRect(card);
      final art = tester.getRect(scene);
      final glass = tester.getRect(panel);
      expect(art.width / art.height, closeTo(2, 0.01), reason: 'the scene keeps its own proportions: the star and the road are not cut');
      expect(art.top, closeTo(box.top + 1, 1.01));
      expect(glass.top, closeTo(art.bottom - 56, 0.5), reason: 'the road runs into the panel, the star stays above it');
      expect(glass.left, closeTo(box.left + 12, 1.01));
      expect(glass.right, closeTo(box.right - 12, 1.01));
      for (final k in <String>['mission-ribbon', 'mission-title', 'mission-where', 'mission-priority', 'mission-start', 'mission-done']) {
        expect(find.descendant(of: panel, matching: find.byKey(Key(k))), findsOneWidget, reason: '$k sits on the panel, never on the picture');
      }
      expect(tester.widget<ExcludeSemantics>(find.ancestor(of: scene, matching: find.byType(ExcludeSemantics)).first).excluding, isTrue, reason: 'the picture is not read aloud');

      // the ribbon: the scrim colour on the gold (4.5:1 by the palette gate), the site's words
      final ribbon = find.byKey(const Key('mission-ribbon'));
      expect(tester.widget<Text>(find.descendant(of: ribbon, matching: find.text(tr('today.mission.ribbon')))).style!.color, c.scrim);
      expect(((tester.widget<DecoratedBox>(find.descendant(of: ribbon, matching: find.byType(DecoratedBox)).first)).decoration as BoxDecoration).color, c.accent2);
      expect(tester.widget<Text>(find.byKey(const Key('mission-title'))).style!.color, c.fg);
      expect(tester.widget<Text>(find.byKey(const Key('mission-where'))).data, 'مشروع المبيعات · متأخرة يومين');
      expect(tester.widget<Text>(find.byKey(const Key('mission-where'))).style!.color, c.fgMuted);
      // «عاجلة» in the danger colour on a solid capsule, never on the glass
      final mark = find.byKey(const Key('mission-priority'));
      expect(((tester.widget<DecoratedBox>(mark)).decoration as BoxDecoration).color, c.surface2);
      expect(tester.widget<Text>(find.descendant(of: mark, matching: find.byType(Text))).style!.color, c.danger);
      expect(tester.getSize(find.byKey(const Key('mission-start'))).height, greaterThanOrEqualTo(44));
      expect(tester.getSize(find.byKey(const Key('mission-done'))).height, greaterThanOrEqualTo(44));
      // the buttons' words are in the theme's font: a bare style would fall back to a font with no Arabic and draw boxes
      String? fontOf(String key, String words) => tester
          .renderObject<RenderParagraph>(find.descendant(of: find.descendant(of: find.byKey(Key(key)), matching: find.text(words)), matching: find.byType(RichText)))
          .text
          .style
          ?.fontFamily;
      final appFont = Theme.of(tester.element(card)).textTheme.labelLarge!.fontFamily;
      expect(appFont, isNotNull);
      expect(fontOf('mission-start', tr('today.mission.start')), appFont);
      expect(fontOf('mission-done', tr('today.mission.done')), appFont);
      // the site's `aria-label`: a reader hears which task «خلّصتها» finishes, as a button of its own; the card around it is not a button
      expect(
        tester.getSemantics(find.byKey(const Key('mission-done'))),
        isSemantics(label: tr('today.mission.done_aria', <String, Object?>{'title': 'سدّد الفاتورة'}), isButton: true, hasTapAction: true),
      );
      expect(tester.getSemantics(find.byKey(const Key('mission-title'))), isSemantics(isButton: false));

      // «ابدأ المهمّة» opens its page
      await tapKey(tester, 'mission-start');
      expect(app.api.calls, contains('GET /api/tasks/a/sheet'));
    });

    testWidgets('the glass panel spans the card, 12 from each side, however few its words', (tester) async {
      await openApp(tester, setUp: (w) => w.today = todayJson(today: <Map<String, dynamic>>[todayTask('s', 'اتصل', project: '')]));
      await go(tester, 'nav-today');
      final box = tester.getRect(find.byKey(const Key('today-mission')));
      final glass = tester.getRect(find.byKey(const Key('mission-panel')));
      expect(glass.left, closeTo(box.left + 12, 1.01));
      expect(glass.right, closeTo(box.right - 12, 1.01));
    });

    testWidgets('«المهمّة الجاية» in a flat theme is a plain card: no picture, no glass; with nothing due it says so in the site\'s words', (tester) async {
      await openApp(tester, theme: 'tg-day', setUp: (w) {
        w.today = todayJson(later: <Map<String, dynamic>>[todayTask('c', 'جرد المخزن', due: 'بعد 3 أيام')]);
      });
      await go(tester, 'nav-today');
      expect(themeOf('tg-day').dusk, isFalse);
      final card = find.byKey(const Key('today-mission'));
      expect(find.descendant(of: card, matching: find.byKey(const Key('mission-flat'))), findsOneWidget);
      expect(find.descendant(of: card, matching: find.byType(Image)), findsNothing);
      expect(find.descendant(of: card, matching: find.byType(Glass)), findsNothing);
      expect(((tester.widget<Container>(card)).decoration as BoxDecoration).borderRadius, BorderRadius.circular(themeOf('tg-day').cardRadius), reason: 'the site\'s card corner of the theme');
      expect(find.descendant(of: card, matching: find.text(tr('today.empty.title'))), findsOneWidget, reason: 'nowhere to add: the card does not point to a form');
      expect(find.byKey(const Key('mission-start')), findsNothing);
      expect(find.byKey(const Key('today-nothing')), findsOneWidget, reason: 'nothing due but later work: the day\'s heading says so, as the site\'s group does');
    });

    testWidgets('a tick closes the task through the site and it leaves the list at once; a refusal puts it back with the site\'s sentence', (tester) async {
      final app = await openApp(tester, setUp: (w) {
        w.today = todayJson(today: <Map<String, dynamic>>[todayTask('b', 'اتصل بالمورّد'), todayTask('d', 'أرسل العرض')]);
      });
      await go(tester, 'nav-today');
      await tapKey(tester, 'tick-b');
      expect((app.work.wrote('POST', '/api/tasks/b/complete').single.body as Map)['complete'], true);
      expect(find.text(tr('today.done_toast')), findsOneWidget);
      expect(find.byKey(const Key('today-task-d')), findsOneWidget);

      app.work.refuse['POST /api/tasks/d/complete'] = failureOf(403, '{"error":"forbidden","message":"assign.not_allowed"}');
      await tapKey(tester, 'tick-d');
      expect(find.byKey(const Key('today-task-d')), findsOneWidget, reason: 'the site refused: the task is back');
      expect(find.text(tr('assign.not_allowed')), findsOneWidget);
    });

    testWidgets('a task the person may not close has its tick off', (tester) async {
      await openApp(tester, setUp: (w) {
        w.today = todayJson(today: <Map<String, dynamic>>[todayTask('x', 'مهمة غيري', editable: false)]);
      });
      await go(tester, 'nav-today');
      final tick = tester.widget<IconButton>(find.byKey(const Key('tick-x')));
      expect(tick.onPressed, isNull);
    });

    testWidgets('quick add: the site\'s own project and board, the person as the one, the day the site wrote', (tester) async {
      final app = await openApp(tester, setUp: (w) {
        w.today = todayJson(today: <Map<String, dynamic>>[todayTask('b', 'اتصل بالمورّد')], quickAdd: quickAddJson());
      });
      await go(tester, 'nav-today');
      // «مهمة جديدة»: the round accent button at the bottom end opens the quick add in a sheet
      await tapKey(tester, 'today-new-task');
      expect(find.byKey(const Key('quick-add-title')), findsOneWidget);
      await typeInto(tester, 'quick-add-field', '  راجع العقد  ');
      await tapKey(tester, 'quick-day-tomorrow');
      await tapKey(tester, 'quick-add-send');
      final sent = app.work.wrote('POST', '/api/tasks').firstWhere((w) => w.path == '/api/tasks').body as Map;
      expect(sent, <String, Object?>{'workspaceId': 's1', 'projectId': 'p1', 'boardId': 'b1', 'title': 'راجع العقد', 'assigneeId': 'u1', 'dueDate': '2026-12-13T10:00:00.000Z'});
      expect(find.text(tr('today.quick.added_in', <String, Object?>{'name': 'المبيعات'})), findsOneWidget);
      expect(find.byKey(const Key('quick-add-field')), findsNothing, reason: 'the sheet closed once the site took the task');
    });

    testWidgets('«مهمة جديدة» is the round accent glass button at the bottom end, above the bar; nowhere to add: no button, the site\'s line instead', (tester) async {
      await openApp(tester, setUp: (w) => w.today = todayJson(today: <Map<String, dynamic>>[todayTask('b', 'اتصل بالمورّد')], quickAdd: quickAddJson()));
      await go(tester, 'nav-today');
      final add = find.byKey(const Key('today-new-task'));
      final button = tester.widget<GlassButton>(add);
      expect(button.tone, GlassTone.accent);
      expect(button.size, 56);
      expect(button.label, tr('task.new'));
      final at = tester.getRect(add);
      final bar = tester.getRect(find.byKey(const Key('nav-bar')));
      final screen = tester.getSize(find.byType(ZakiApp));
      expect(at.left, closeTo(16, 0.5), reason: 'the end of a right-to-left screen is its left');
      expect(at.bottom, lessThanOrEqualTo(bar.top - 8), reason: 'above the bar, never on it');
      expect(at.right, lessThan(screen.width / 2));
      expect(find.byKey(const Key('quick-add-field')), findsNothing, reason: 'the line to add is in the sheet, not on the day');
    });

    // ── the independent review of step 7a ──────────────────────────────────────────────────────────────────────

    testWidgets('with nothing due the card points to «مهمة جديدة», the round button that is there (the site\'s sentence points to a form under it)', (tester) async {
      await openApp(tester, setUp: (w) => w.today = todayJson(later: <Map<String, dynamic>>[todayTask('c', 'جرد المخزن', due: 'بعد 3 أيام')], quickAdd: quickAddJson()));
      await go(tester, 'nav-today');
      final card = find.byKey(const Key('today-mission'));
      expect(find.descendant(of: card, matching: find.text(tr('appshell.today.mission_empty'))), findsOneWidget);
      expect(find.descendant(of: card, matching: find.text(tr('today.mission.empty_body'))), findsNothing);
      expect(find.byKey(const Key('today-new-task')), findsOneWidget);
    });

    testWidgets('closed by the owner while a day is kept: «ما إلك صلاحية», and no «مهمة جديدة» over it', (tester) async {
      final kv = MemoryKvStore();
      await kv.write(todayCacheKey, todayJson(today: <Map<String, dynamic>>[todayTask('b', 'اتصل بالمورّد')], quickAdd: quickAddJson()));
      await openApp(tester, kv: kv, setUp: (w) => w.todayFailure = failureOf(403, '{"error":"forbidden","message":"section.view_denied"}'));
      await go(tester, 'nav-today');
      expect(find.text(tr('section.view_denied')), findsOneWidget);
      expect(find.byKey(const Key('today-new-task')), findsNothing);
    });

    testWidgets('the new-task sheet stands above the keyboard on a small phone with large text, and scrolls to its button', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await openApp(tester, size: const Size(640, 1136), setUp: (w) {
        w.today = todayJson(today: <Map<String, dynamic>>[todayTask('b', 'اتصل بالمورّد')], quickAdd: quickAddJson(targets: 2));
        w.refuse['POST /api/tasks'] = failureOf(403, '{"error":"forbidden","message":"assign.not_allowed"}');
      });
      await go(tester, 'nav-today');
      await tapKey(tester, 'today-new-task');
      await typeInto(tester, 'quick-add-field', 'مهمة');
      await tapKey(tester, 'quick-add-send'); // refused: the sentence makes the form taller
      expect(find.byKey(const Key('quick-add-error')), findsOneWidget);
      // the keyboard comes up: 260 of the 568
      tester.view.viewInsets = const FakeViewPadding(bottom: 520);
      await tester.pumpAndSettle();
      const keyboardTop = 568 - 260;
      final send = find.byKey(const Key('quick-add-send'));
      await tester.ensureVisible(send);
      await tester.pumpAndSettle();
      expect(tester.getRect(send).bottom, lessThanOrEqualTo(keyboardTop), reason: '«أضف المهمة» can be reached above the keyboard');
      expect(tester.getRect(find.byKey(const Key('quick-add-scroll'))).bottom, lessThanOrEqualTo(keyboardTop), reason: 'nothing of the form lies under the keyboard');
    });

    testWidgets('the new-task sheet stays clear of the phone\'s own bar (edge to edge), the keyboard down', (tester) async {
      tester.view.padding = const FakeViewPadding(bottom: 96);
      tester.view.viewPadding = const FakeViewPadding(bottom: 96);
      await openApp(tester, setUp: (w) => w.today = todayJson(today: <Map<String, dynamic>>[todayTask('b', 'اتصل بالمورّد')], quickAdd: quickAddJson()));
      await go(tester, 'nav-today');
      await tapKey(tester, 'today-new-task');
      expect(tester.getRect(find.byKey(const Key('quick-add-send'))).bottom, lessThanOrEqualTo(800 - 48), reason: 'a tap on «أضف المهمة» never lands on the phone\'s back and home');
    });

    testWidgets('while the task is on its way nothing in the sheet changes; on success the sheet alone closes, whatever opened above it', (tester) async {
      final app = await openApp(tester, setUp: (w) => w.today = todayJson(today: <Map<String, dynamic>>[todayTask('b', 'اتصل بالمورّد')], quickAdd: quickAddJson(targets: 2)));
      final gate = Completer<void>();
      final site = app.api.server!;
      app.api.server = (method, path, query, body) async {
        if (method == 'POST' && path == '/api/tasks') await gate.future;
        return site(method, path, query, body);
      };
      await go(tester, 'nav-today');
      await tapKey(tester, 'today-new-task');
      await typeInto(tester, 'quick-add-field', 'راجع العقد');
      await tester.tap(find.byKey(const Key('quick-add-send')));
      await tester.pump();
      // on its way: the choices it was sent with stay, and no list of projects can open over the sheet
      expect(tester.widget<DropdownButton<int>>(find.byKey(const Key('quick-target'))).onChanged, isNull);
      expect(tester.widget<ChoiceChip>(find.byKey(const Key('quick-day-today'))).onSelected, isNull);
      expect(tester.widget<TextField>(find.byKey(const Key('quick-add-field'))).readOnly, isTrue);
      // something opens above the sheet meanwhile (the ring of a call does): the answer closes the sheet, never that
      final navigator = Navigator.of(tester.element(find.byKey(const Key('quick-add-title'))));
      unawaited(navigator.push(MaterialPageRoute<void>(builder: (_) => const SizedBox(key: Key('over-the-sheet')))));
      await tester.pumpAndSettle();
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('over-the-sheet')), findsOneWidget, reason: 'what stood above the sheet is still there');
      expect(find.byKey(const Key('quick-add-title'), skipOffstage: false), findsNothing, reason: 'the sheet itself closed');
      expect(app.work.wrote('POST', '/api/tasks').where((w) => w.path == '/api/tasks'), hasLength(1));
    });

    testWidgets('no project to add to: no «مهمة جديدة», the site\'s line where the form was', (tester) async {
      await openApp(tester, setUp: (w) => w.today = todayJson(today: <Map<String, dynamic>>[todayTask('b', 'اتصل بالمورّد')], quickAdd: quickAddJson(targets: 0)));
      await go(tester, 'nav-today');
      expect(find.byKey(const Key('today-new-task')), findsNothing);
      await tester.dragUntilVisible(find.byKey(const Key('quick-no-target')), find.byKey(const Key('today-list')), const Offset(0, -300));
      expect(find.text(tr('today.quick.no_target_title')), findsOneWidget);
    });

    testWidgets('an empty line adds nothing; with several projects the person chooses; a refusal keeps the text', (tester) async {
      final app = await openApp(tester, setUp: (w) {
        w.today = todayJson(quickAdd: quickAddJson(targets: 2));
        w.refuse['POST /api/tasks'] = failureOf(403, '{"error":"forbidden","message":"assign.not_allowed"}');
      });
      await go(tester, 'nav-today');
      await tapKey(tester, 'today-new-task');
      await tapKey(tester, 'quick-add-send');
      expect(app.work.wrote('POST', '/api/tasks').where((w) => w.path == '/api/tasks'), isEmpty);
      expect(find.byKey(const Key('quick-target')), findsOneWidget);
      await typeInto(tester, 'quick-add-field', 'مهمة');
      await tapKey(tester, 'quick-add-send');
      expect(find.descendant(of: find.byKey(const Key('quick-add-error')), matching: find.text(tr('assign.not_allowed'))), findsOneWidget, reason: 'the refusal is said in the sheet');
      expect(tester.widget<TextField>(find.byKey(const Key('quick-add-field'))).controller!.text, 'مهمة');
    });

    testWidgets('what waits for the person, mentions (a tap opens the chat), follow-ups, reminders and pinned tasks', (tester) async {
      final app = await openApp(tester, setUp: (w) {
        w.today = todayJson(
          today: <Map<String, dynamic>>[todayTask('b', 'اتصل بالمورّد')],
          waiting: <String, dynamic>{
            'total': 2,
            'rows': <Object>[
              <String, dynamic>{'id': 'w1', 'kind': 'TASK_REQUEST', 'title': 'طلب تسليم: تقرير', 'href': '/tasks/t9', 'place': 'المبيعات', 'at': '2026-12-12T08:00:00.000Z'},
              <String, dynamic>{'id': 'w2', 'kind': 'APPROVAL', 'title': 'موافقة على شراء', 'href': '/approvals/w2', 'place': null, 'at': '2026-12-12T07:00:00.000Z'},
            ],
          },
          mentions: <String, dynamic>{
            'total': 2,
            'rows': <Object>[
              <String, dynamic>{'id': 'dm1', 'title': 'سارة', 'count': 2, 'href': '/chat/dm1', 'place': null, 'at': null},
            ],
          },
          followUps: <Map<String, dynamic>>[<String, dynamic>{'id': 'f1', 'title': 'تذكرة العميل', 'dueLabel': 'أمس', 'late': true}],
          pinned: <Map<String, dynamic>>[<String, dynamic>{'id': 'p9', 'key': 'ZK-9', 'title': 'مهمة مثبّتة', 'dueDate': null, 'completed': false, 'projectName': 'مشروع'}],
          remindersOn: true,
        );
        w.reminders = <Map<String, dynamic>>[
          <String, dynamic>{'id': 'r1', 'title': 'اتصل بأمي', 'dueAt': inDays(1), 'status': 'PENDING', 'fired': false, 'taskId': null},
          <String, dynamic>{'id': 'r2', 'title': 'مذكّرة قديمة', 'dueAt': inDays(-1), 'status': 'DISMISSED', 'fired': true, 'taskId': null},
        ];
      });
      await go(tester, 'nav-today');
      await tester.dragUntilVisible(find.text('اتصل بأمي'), find.byKey(const Key('today-list')), const Offset(0, -300));
      // dragUntilVisible ends with a jump that is laid out only on the next frame: the lines around the reminder are built then
      await tester.pump();
      expect(find.text(tr('appshell.work.waiting')), findsOneWidget);
      expect(find.text('طلب تسليم: تقرير'), findsOneWidget);
      expect(find.text('موافقة على شراء'), findsOneWidget, reason: 'a page the app does not have yet is still a line');
      expect(find.text(tr('today.follow.title')), findsOneWidget);
      expect(find.text('اتصل بأمي'), findsOneWidget);
      expect(find.text('مذكّرة قديمة'), findsNothing, reason: 'a dismissed reminder is not shown');
      expect(find.text('مهمة مثبّتة'), findsOneWidget);

      await tapKey(tester, 'reminder-done-r1');
      expect(app.work.wrote('DELETE', '/api/reminders/r1'), hasLength(1));
      expect(find.text('اتصل بأمي'), findsNothing);

      await tester.dragUntilVisible(find.text('سارة'), find.byKey(const Key('today-list')), const Offset(0, 300));
      await tester.tap(find.descendant(of: find.byKey(const Key('today-list')), matching: find.text('سارة')));
      await tester.pumpAndSettle();
      expect(find.byType(ConversationScreen), findsOneWidget);
    });

    testWidgets('a person with no space is told so; a section closed to them says so', (tester) async {
      await openApp(tester, setUp: (w) => w.today = todayJson(hasSpaces: false));
      await go(tester, 'nav-today');
      expect(find.text(tr('today.empty.no_space_title')), findsOneWidget);
    });

    testWidgets('closed by the owner (403): the section says so, not an empty day', (tester) async {
      await openApp(tester, setUp: (w) => w.todayFailure = failureOf(403, '{"error":"forbidden","message":"section.view_denied"}'));
      await go(tester, 'nav-today');
      expect(find.text(tr('section.view_denied')), findsOneWidget);
    });

    testWidgets('no network: the day the phone kept stays on screen with a quiet bar; with nothing kept there is a failure and a retry', (tester) async {
      final kv = MemoryKvStore();
      await kv.write(todayCacheKey, todayJson(today: <Map<String, dynamic>>[todayTask('b', 'اتصل بالمورّد')]));
      final app = await openApp(tester, kv: kv, setUp: (w) => w.todayFailure = offlineFailure('appshell.net.offline'));
      await go(tester, 'nav-today');
      expect(find.byKey(const Key('today-task-b')), findsOneWidget);
      expect(find.byKey(const Key('work-offline')), findsOneWidget);
      app.work.todayFailure = null;
      app.work.today = todayJson(today: <Map<String, dynamic>>[todayTask('z', 'مهمة جديدة من الخادم')]);
      await tester.drag(find.byKey(const Key('today-list')), const Offset(0, 400));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('today-task-z')), findsOneWidget);
      expect(find.byKey(const Key('work-offline')), findsNothing);
    });

    testWidgets('nothing kept and no network: a failure with «جرّب مرة ثانية» that works', (tester) async {
      final app = await openApp(tester, setUp: (w) => w.todayFailure = failureOf(500, '{"error":"internal"}'));
      await go(tester, 'nav-today');
      expect(find.text(tr('mytasks.error.load')), findsOneWidget);
      app.work.todayFailure = null;
      app.work.today = todayJson(today: <Map<String, dynamic>>[todayTask('b', 'اتصل بالمورّد')]);
      await tapKey(tester, 'work-retry');
      expect(find.byKey(const Key('today-task-b')), findsOneWidget);
    });
  });

  group('«مهامي»', () {
    testWidgets('a row says the first line of the task\'s description under its title; a task with none says nothing', (tester) async {
      await openApp(tester, setUp: (w) {
        w.myWork['today'] = myWorkJson('today', <Map<String, dynamic>>[
          workRow('t1', 'جهّز العرض', description: '\n  اتفقنا على النسخة الثانية  \nوسطر تاني'),
          workRow('t2', 'أرسل التقرير'),
        ]);
      });
      await go(tester, 'nav-tasks');
      expect(find.descendant(of: find.byKey(const ValueKey<String>('mywork-t1')), matching: find.text('اتفقنا على النسخة الثانية')), findsOneWidget);
      expect(find.text('وسطر تاني'), findsNothing);
      expect(find.descendant(of: find.byKey(const ValueKey<String>('mywork-t2')), matching: find.byKey(const Key('task-summary'))), findsNothing);
    });

    testWidgets('the six tabs with their counts; a tab asks the site for itself; a tick closes and reopens', (tester) async {
      final app = await openApp(tester, setUp: (w) {
        w.myWork['today'] = myWorkJson('today', <Map<String, dynamic>>[workRow('t1', 'جهّز العرض', due: inDays(0)), workRow('t2', 'أرسل التقرير', due: inDays(1))]);
        w.myWork['overdue'] = myWorkJson('overdue', <Map<String, dynamic>>[workRow('t3', 'مهمة قديمة', due: inDays(-1), priority: 'URGENT')]);
        w.myWork['completed'] = myWorkJson('completed', <Map<String, dynamic>>[workRow('t4', 'خلصت', done: true)]);
      });
      await go(tester, 'nav-tasks');
      for (final t in <String>['today', 'overdue', 'upcoming', 'mine', 'created', 'completed']) {
        expect(find.byKey(Key('mywork-tab-$t')), findsOneWidget);
      }
      final overdue = find.byKey(const Key('mywork-tab-overdue'));
      expect(find.descendant(of: overdue, matching: find.text(tr('mywork.tab.overdue'))), findsOneWidget);
      expect(tester.widget<CountBadge>(find.descendant(of: overdue, matching: find.byType(CountBadge))).count, 1, reason: 'the count of the tab, from the same answer');
      expect(find.byKey(const ValueKey<String>('mywork-t1')), findsOneWidget);
      expect(find.text(tr('time.today')), findsWidgets);

      await tapKey(tester, 'mywork-tab-overdue');
      expect(app.work.myWorkTabsAsked, contains('overdue'));
      expect(find.byKey(const ValueKey<String>('mywork-t3')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('mywork-t1')), findsNothing);

      await tapKey(tester, 'tick-t3');
      expect((app.work.wrote('POST', '/api/tasks/t3/complete').single.body as Map)['complete'], true);

      await tapKey(tester, 'mywork-tab-completed');
      await tapKey(tester, 'tick-t4');
      expect((app.work.wrote('POST', '/api/tasks/t4/complete').single.body as Map)['complete'], false, reason: 'a done task is reopened by its tick');
    });

    testWidgets('the head is the chat list\'s: the title, then the filter and the search in one glass pill, the six tabs in one glass strip the rows start under', (tester) async {
      await openApp(tester, setUp: (w) {
        w.myWork['today'] = myWorkJson('today', <Map<String, dynamic>>[workRow('t1', 'جهّز العرض', due: inDays(0)), workRow('t2', 'أرسل التقرير', due: inDays(1))]);
      });
      await go(tester, 'nav-tasks');
      expect(find.byType(AppBar), findsNothing, reason: 'no flat strip on top: the chat list\'s head');
      final title = find.byKey(const Key('mywork-title'));
      expect(tester.widget<Text>(title).data, tr('mywork.title'));
      expect(tester.widget<Text>(title).style!.fontSize, 26);
      final pill = find.ancestor(of: find.byKey(const Key('filter-button-tasks')), matching: find.byType(GlassPill));
      expect(pill, findsOneWidget);
      expect(find.descendant(of: pill, matching: find.byKey(const Key('mywork-search-toggle'))), findsOneWidget, reason: 'the filter and the search share one pill');
      expect(tester.getRect(pill).left, lessThan(tester.getRect(title).left), reason: 'the pill at the end (the left in Arabic), the title at the start');
      final strip = find.byKey(const Key('mywork-tabs'));
      expect(tester.widget(strip), isA<GlassTabStrip>());
      expect(tester.getRect(find.byKey(const ValueKey<String>('mywork-t1'))).top, greaterThanOrEqualTo(tester.getRect(strip).bottom), reason: 'the first row starts under the strip; the rows scroll beneath it');
      expect(find.byKey(const Key('filter-search-tasks')), findsNothing, reason: 'the search is behind its button, as on the chat list');
    });

    testWidgets('the search opens as a glass field in the title\'s place, filters as it is typed, and its way out clears the words', (tester) async {
      await openApp(tester, setUp: (w) {
        w.myWork['today'] = myWorkJson('today', <Map<String, dynamic>>[workRow('t1', 'جهّز العرض', due: inDays(0)), workRow('t2', 'أرسل التقرير', due: inDays(1))]);
      });
      await go(tester, 'nav-tasks');
      await tapKey(tester, 'mywork-search-toggle');
      expect(find.byKey(const Key('mywork-title')), findsNothing);
      expect(tester.widget(find.byKey(const Key('mywork-search-pill'))), isA<Glass>());
      await tester.enterText(find.byKey(const Key('filter-search-tasks')), 'التقرير');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('mywork-t2')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('mywork-t1')), findsNothing);

      // the words stay with the list: back from another place the field is open with them, so nothing is hidden by words out of sight
      await go(tester, 'nav-today');
      await go(tester, 'nav-tasks');
      expect(tester.widget<TextField>(find.byKey(const Key('filter-search-tasks'))).controller!.text, 'التقرير');
      expect(find.byKey(const ValueKey<String>('mywork-t1')), findsNothing);

      await tapKey(tester, 'mywork-search-toggle');
      expect(find.byKey(const Key('mywork-title')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('mywork-t1')), findsOneWidget, reason: 'closing the search clears its words');
      expect(find.byKey(const ValueKey<String>('mywork-t2')), findsOneWidget);
    });

    // the review of step 7a: the kept filter is read from the phone after «مهامي» opened, so its words came without the field that shows them
    testWidgets('words kept from the last run open the search by themselves: nothing is hidden by words out of sight', (tester) async {
      final kv = MemoryKvStore();
      await kv.write('filter:tasks', const ListFilter(query: 'التقرير').toJson());
      await openApp(tester, kv: kv, setUp: (w) {
        w.myWork['today'] = myWorkJson('today', <Map<String, dynamic>>[workRow('t1', 'جهّز العرض', due: inDays(0)), workRow('t2', 'أرسل التقرير', due: inDays(1))]);
      });
      await go(tester, 'nav-tasks');
      expect(find.byKey(const Key('mywork-search-pill')), findsOneWidget);
      expect(tester.widget<TextField>(find.byKey(const Key('filter-search-tasks'))).controller!.text, 'التقرير');
      expect(find.byKey(const ValueKey<String>('mywork-t1')), findsNothing);
      expect(find.byKey(const ValueKey<String>('mywork-t2')), findsOneWidget);
    });

    testWidgets('a refused tick is put back with the site\'s sentence', (tester) async {
      final app = await openApp(tester, setUp: (w) {
        w.myWork['today'] = myWorkJson('today', <Map<String, dynamic>>[workRow('t1', 'جهّز العرض')]);
        w.refuse['POST /api/tasks/t1/complete'] = failureOf(403, '{"error":"forbidden","message":"assign.not_allowed"}');
      });
      await go(tester, 'nav-tasks');
      await tapKey(tester, 'tick-t1');
      expect(find.text(tr('assign.not_allowed')), findsOneWidget);
      expect(find.byIcon(Icons.radio_button_unchecked), findsOneWidget);
      expect(app.work.wrote('POST', 'complete'), hasLength(1));
    });

    testWidgets('an empty tab says so; a closed grid says so; the failure has a retry', (tester) async {
      final app = await openApp(tester);
      await go(tester, 'nav-tasks');
      expect(find.text(tr('mytasks.empty.title')), findsOneWidget);

      app.work.myWorkFailure = failureOf(403, '{"error":"forbidden","message":"section.view_denied"}');
      await tapKey(tester, 'mywork-tab-mine');
      expect(find.text(tr('section.view_denied')), findsOneWidget);
    });

    testWidgets('a person with a failure and nothing kept can try again', (tester) async {
      final app = await openApp(tester, setUp: (w) => w.myWorkFailure = failureOf(500, '{"error":"internal"}'));
      await go(tester, 'nav-tasks');
      expect(find.text(tr('mytasks.error.load')), findsOneWidget);
      app.work.myWorkFailure = null;
      app.work.myWork['today'] = myWorkJson('today', <Map<String, dynamic>>[workRow('t1', 'جهّز العرض')]);
      await tapKey(tester, 'work-retry');
      expect(find.byKey(const ValueKey<String>('mywork-t1')), findsOneWidget);
    });
  });

  group('one task', () {
    testWidgets('the sheet as the site draws it: title, status, priority, day, people, description, steps, comments', (tester) async {
      await openTask(tester, sheet: sheetJson('t1', due: inDays(1), comments: <Map<String, dynamic>>[
        <String, dynamic>{'id': 'cm1', 'author': 'سارة', 'authorId': 'u2', 'body': 'جاهزة للمراجعة', 'createdAt': '2026-12-11T10:00:00.000Z'},
      ]));
      expect(find.text('ZK-7'), findsOneWidget);
      expect(find.text('جهّز العرض'), findsWidgets);
      expect(find.descendant(of: find.byKey(const Key('task-status')), matching: find.text('قيد التنفيذ')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('task-priority')), matching: find.text(tr('priority.NORMAL'))), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('task-due')), matching: find.text(tr('time.tomorrow'))), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('task-people')), matching: find.text('أحمد')), findsOneWidget);
      expect(find.text('وصف قصير'), findsOneWidget);
      await tester.dragUntilVisible(find.text('جاهزة للمراجعة'), find.byKey(const Key('task-body')), const Offset(0, -300));
      expect(find.text('اكتب المسودة'), findsOneWidget);
      expect(find.text('جاهزة للمراجعة'), findsOneWidget);
    });

    testWidgets('priority and status go through the task\'s own routes; the sheet is read again', (tester) async {
      final app = await openTask(tester);
      await tapKey(tester, 'task-priority');
      await tapKey(tester, 'pick-URGENT');
      expect((app.work.wrote('PATCH', '/api/tasks/t1').single.body as Map), <String, Object?>{'priority': 'URGENT'});
      expect(find.descendant(of: find.byKey(const Key('task-priority')), matching: find.text(tr('priority.URGENT'))), findsOneWidget);

      // the page is taller now (visibility and pin rows): bring its top back under the finger first
      await tester.drag(find.byKey(const Key('task-body')), const Offset(0, 600));
      await tester.pumpAndSettle();
      await tapKey(tester, 'task-status');
      await tapKey(tester, 'pick-c2');
      expect(app.work.wrote('POST', '/api/tasks/t1/move').single.body, <String, Object?>{'columnId': 'c2'});
      expect(find.descendant(of: find.byKey(const Key('task-status')), matching: find.text('منتهي')), findsOneWidget);
    });

    testWidgets('«مين بيشوفها؟»: going to the whole space is warned and confirmed; going back to the people on it is one pick', (tester) async {
      final app = await openTask(tester);
      expect(find.byKey(const Key('task-visibility-hint')), findsNothing);
      expect(find.descendant(of: find.byKey(const Key('task-visibility')), matching: find.text(tr('taskpriv.space'))), findsOneWidget);
      await tapKey(tester, 'task-visibility');
      await tapKey(tester, 'pick-PARTICIPANTS');
      expect(app.work.wrote('PATCH', '/api/tasks/t1').single.body, <String, Object?>{'visibility': 'PARTICIPANTS'});
      expect(find.descendant(of: find.byKey(const Key('task-visibility')), matching: find.text(tr('taskpriv.participants'))), findsOneWidget);
      expect(find.byKey(const Key('task-visibility-hint')), findsOneWidget);
      expect(find.byKey(const Key('task-pill-private')), findsOneWidget);

      await tapKey(tester, 'task-visibility');
      await tapKey(tester, 'pick-SPACE');
      expect(find.byKey(const Key('visibility-warning')), findsOneWidget);
      expect(find.textContaining(tr('taskpriv.warn_public')), findsOneWidget);
      expect(app.work.wrote('PATCH', '/api/tasks/t1'), hasLength(1), reason: 'nothing is sent before the person says yes');
      await tapKey(tester, 'visibility-public-yes');
      expect((app.work.wrote('PATCH', '/api/tasks/t1').last.body as Map), <String, Object?>{'visibility': 'SPACE', 'confirmPublic': true});
      expect(find.byKey(const Key('task-pill-private')), findsNothing);
    });

    testWidgets('«ثبّت» pins and un-pins through the site\'s door; the site\'s refusal is shown as it is', (tester) async {
      final app = await openTask(tester);
      expect(find.byKey(const Key('task-pill-pinned')), findsNothing);
      expect(find.descendant(of: find.byKey(const Key('task-pin')), matching: find.text(tr('pin.button'))), findsOneWidget);
      await tapKey(tester, 'task-pin');
      expect(app.work.wrote('POST', '/api/tasks/t1/pin').single.body, <String, Object?>{'pinned': true});
      expect(find.byKey(const Key('task-pill-pinned')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('task-pin')), matching: find.text(tr('pin.unpin'))), findsOneWidget);
      await tapKey(tester, 'task-pin');
      expect(app.work.wrote('POST', '/api/tasks/t1/pin').last.body, <String, Object?>{'pinned': false});
      expect(find.byKey(const Key('task-pill-pinned')), findsNothing);

      app.work.refuse['POST /api/tasks/t1/pin'] = failureOf(403, '{"error":"forbidden","message":"task.visibility_denied"}');
      await tapKey(tester, 'task-pin');
      expect(find.text(tr('task.visibility_denied')), findsOneWidget);
      expect(find.byKey(const Key('task-pill-pinned')), findsNothing);
    });

    testWidgets('title and description are edited in a box; the same text changes nothing', (tester) async {
      final app = await openTask(tester);
      await tapKey(tester, 'task-title');
      await tester.enterText(find.byKey(const Key('ask-text')), '  عنوان جديد ');
      await tapKey(tester, 'ask-ok');
      expect(app.work.wrote('PATCH', '/api/tasks/t1').single.body, <String, Object?>{'title': 'عنوان جديد'});

      await tapKey(tester, 'task-description');
      await tapKey(tester, 'ask-ok');
      expect(app.work.wrote('PATCH', '/api/tasks/t1'), hasLength(1), reason: 'an unchanged description is not written');

      await tapKey(tester, 'task-description');
      await tester.enterText(find.byKey(const Key('ask-text')), 'تفاصيل أطول');
      await tapKey(tester, 'ask-ok');
      expect(app.work.wrote('PATCH', '/api/tasks/t1').last.body, <String, Object?>{'description': 'تفاصيل أطول'});
    });

    testWidgets('a day is chosen from the calendar and can be cleared', (tester) async {
      final app = await openTask(tester, sheet: sheetJson('t1', due: inDays(2)));
      await tapKey(tester, 'task-due-clear');
      expect(app.work.wrote('PATCH', '/api/tasks/t1').single.body, <String, Object?>{'dueDate': null});
      expect(find.descendant(of: find.byKey(const Key('task-due')), matching: find.text(tr('today.quick.no_date'))), findsOneWidget);

      await tapKey(tester, 'task-due');
      await tester.tap(find.descendant(of: find.byType(Dialog), matching: find.byType(TextButton)).last);
      await tester.pumpAndSettle();
      final body = app.work.wrote('PATCH', '/api/tasks/t1').last.body as Map;
      expect(body['dueDate'], dayText(DateTime.now()), reason: 'the calendar opens on today; OK writes a plain day');
    });

    testWidgets('«لمين»: a person of the same or lower rank is given the task; a higher one is only asked, and the person is told', (tester) async {
      final app = await openTask(tester);
      await tapKey(tester, 'task-people');
      expect(find.text('${tr('taskreq.tag')} · ${tr('taskreq.hint')}'), findsOneWidget, reason: 'the higher rank is marked');
      await tapKey(tester, 'person-u3');
      await tapKey(tester, 'people-save');
      expect(app.work.wrote('PATCH', '/api/tasks/t1').single.body, <String, Object?>{'assigneeIds': <String>['u1', 'u3']});
      expect(find.text(tr('taskreq.created')), findsNothing);
      expect(find.descendant(of: find.byKey(const Key('task-people')), matching: find.text('أحمد · ليلى')), findsOneWidget);

      await tapKey(tester, 'task-people');
      await tapKey(tester, 'person-u9');
      await tapKey(tester, 'people-save');
      expect(find.text(tr('taskreq.created')), findsOneWidget);
      expect((app.work.wrote('PATCH', '/api/tasks/t1').last.body as Map)['assigneeIds'], contains('u9'));
    });

    testWidgets('a request to the person: give it back with a reason that cannot be empty', (tester) async {
      final app = await openTask(tester, sheet: sheetJson('t1', requests: <Map<String, dynamic>>[<String, dynamic>{'id': 'rq1', 'mode': 'addressee', 'fromName': 'سارة', 'toName': 'أحمد'}]));
      expect(find.text(tr('taskreq.banner', <String, Object?>{'from': 'سارة'})), findsOneWidget);

      await tapKey(tester, 'request-return');
      await tapKey(tester, 'ask-ok');
      expect(find.text(tr('taskreq.reason_required')), findsOneWidget);
      expect(app.work.wrote('POST', 'request/return'), isEmpty, reason: 'no reason, no request to the site');

      await tapKey(tester, 'request-return');
      await tester.enterText(find.byKey(const Key('ask-text')), ' مشغول هالأسبوع ');
      await tapKey(tester, 'ask-ok');
      expect(app.work.wrote('POST', 'request/return').single.body, <String, Object?>{'reason': 'مشغول هالأسبوع', 'requestId': 'rq1'});
      expect(find.byKey(const Key('request-rq1')), findsNothing);
    });

    testWidgets('accepting a request writes its id and the banner goes', (tester) async {
      final app = await openTask(tester, sheet: sheetJson('t1', requests: <Map<String, dynamic>>[<String, dynamic>{'id': 'rq1', 'mode': 'addressee', 'fromName': 'سارة', 'toName': 'أحمد'}]));
      await tapKey(tester, 'request-accept');
      expect(app.work.wrote('POST', 'request/accept').single.body, <String, Object?>{'requestId': 'rq1'});
      expect(find.text(tr('taskreq.accepted')), findsOneWidget);
      expect(find.byKey(const Key('request-rq1')), findsNothing);
    });

    testWidgets('a request the person asked themselves only says it is waiting', (tester) async {
      await openTask(tester, sheet: sheetJson('t1', requests: <Map<String, dynamic>>[<String, dynamic>{'id': 'rq2', 'mode': 'waiting', 'fromName': 'أحمد', 'toName': 'المدير'}]));
      expect(find.text(tr('taskreq.waiting', <String, Object?>{'to': 'المدير'})), findsOneWidget);
      expect(find.byKey(const Key('request-accept')), findsNothing);
    });

    testWidgets('done and reopen', (tester) async {
      final app = await openTask(tester);
      await tapKey(tester, 'task-done');
      expect(app.work.wrote('POST', 'complete').single.body, <String, Object?>{'complete': true});
      expect(find.text(tr('task.reopen')), findsOneWidget, reason: 'the sheet was read again: it is done now');
      await tapKey(tester, 'task-done');
      expect(app.work.wrote('POST', 'complete').last.body, <String, Object?>{'complete': false});
      expect(find.text(tr('task.complete')), findsOneWidget);
    });

    testWidgets('steps: add, tick, delete', (tester) async {
      final app = await openTask(tester);
      await tester.dragUntilVisible(find.byKey(const Key('step-field')), find.byKey(const Key('task-body')), const Offset(0, -300));
      await tapKey(tester, 'step-tick-st1');
      expect(app.work.wrote('PATCH', '/steps/st1').single.body, <String, Object?>{'done': true});
      await typeInto(tester, 'step-field', ' ابعثها ');
      await tapKey(tester, 'step-add');
      expect(app.work.wrote('POST', '/steps').single.body, <String, Object?>{'title': 'ابعثها'});
      expect(find.text('ابعثها'), findsOneWidget);
      await tapKey(tester, 'step-delete-st2');
      expect(app.work.wrote('DELETE', '/steps/st2'), hasLength(1));
      expect(find.text('راجعها'), findsNothing);
    });

    testWidgets('comments: write one, delete one of mine after a question, never one of somebody else\'s', (tester) async {
      final app = await openTask(tester, sheet: sheetJson('t1', comments: <Map<String, dynamic>>[
        <String, dynamic>{'id': 'cm9', 'author': 'سارة', 'authorId': 'u2', 'body': 'تعليق سارة', 'createdAt': '2026-12-11T10:00:00.000Z'},
      ]));
      await tester.dragUntilVisible(find.byKey(const Key('comment-field')), find.byKey(const Key('task-body')), const Offset(0, -300));
      expect(find.byKey(const Key('comment-delete-cm9')), findsNothing);
      await typeInto(tester, 'comment-field', '   ');
      await tapKey(tester, 'comment-send');
      expect(app.work.wrote('POST', '/comments'), isEmpty, reason: 'a blank comment is not sent');
      await typeInto(tester, 'comment-field', ' تمام، بسلّمها بكرا ');
      await tapKey(tester, 'comment-send');
      expect(app.work.wrote('POST', '/comments').single.body, <String, Object?>{'body': 'تمام، بسلّمها بكرا'});
      expect(find.text('تمام، بسلّمها بكرا'), findsOneWidget);
      expect(tester.widget<TextField>(find.byKey(const Key('comment-field'))).controller!.text, isEmpty);

      await tapKey(tester, 'comment-delete-cm2');
      await tapKey(tester, 'comment-delete-yes');
      expect(app.work.wrote('DELETE', '/comments/cm2'), hasLength(1));
      expect(find.text('تمام، بسلّمها بكرا'), findsNothing);
    });

    testWidgets('read only: the person may read it and change nothing', (tester) async {
      final app = await openTask(tester, sheet: sheetJson('t1', canEdit: false));
      expect(find.byKey(const Key('task-readonly')), findsOneWidget);
      expect(find.byKey(const Key('task-done')), findsNothing);
      expect(find.byKey(const Key('task-pin')), findsNothing);
      await tester.tap(find.byKey(const Key('task-priority')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('pick-URGENT')), findsNothing);
      await tester.tap(find.byKey(const Key('task-title')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('ask-text')), findsNothing);
      await tester.dragUntilVisible(find.text('اكتب المسودة'), find.byKey(const Key('task-body')), const Offset(0, -300));
      expect(find.byKey(const Key('comment-field')), findsNothing);
      expect(find.byKey(const Key('step-field')), findsNothing);
      expect(tester.widget<Checkbox>(find.byKey(const Key('step-tick-st1'))).onChanged, isNull);
      expect(app.work.writes, isEmpty);
    });

    testWidgets('a refusal of a change shows the site\'s sentence and changes nothing on screen', (tester) async {
      final app = await openTask(tester);
      app.work.refuse['PATCH /api/tasks/t1'] = failureOf(403, '{"error":"forbidden","message":"task.visibility_denied"}');
      await tapKey(tester, 'task-priority');
      await tapKey(tester, 'pick-URGENT');
      expect(find.text(tr('task.visibility_denied')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('task-priority')), matching: find.text(tr('priority.NORMAL'))), findsOneWidget);
    });

    testWidgets('«ذكّرني»: a quick moment makes a reminder on this task at an instant in the future', (tester) async {
      final app = await openTask(tester);
      await tapKey(tester, 'task-remind');
      await tapKey(tester, 'remind-2');
      final body = app.work.wrote('POST', '/api/reminders').single.body as Map;
      expect(body['title'], 'جهّز العرض');
      expect(body['taskId'], 't1');
      final at = DateTime.parse(body['dueAt'] as String);
      expect(at.isUtc, isTrue, reason: 'an instant, not a wall time');
      expect(at.isAfter(DateTime.now()), isTrue);
      expect(find.text(tr('reminder.saved')), findsOneWidget);
    });

    testWidgets('a task that is gone says so and is forgotten; one the person may no longer read says that', (tester) async {
      final app = await openTask(tester);
      app.work.sheets.remove('t1');
      await tester.drag(find.byKey(const Key('task-body')), const Offset(0, 700));
      await tester.pumpAndSettle();
      expect(find.text(tr('mytasks.panel.not_found')), findsOneWidget);
    });

    testWidgets('opened from «اليوم»: back to the day, which was read again', (tester) async {
      final app = await openApp(tester, setUp: (w) {
        w.today = todayJson(today: <Map<String, dynamic>>[todayTask('t1', 'جهّز العرض')]);
        w.sheets['t1'] = sheetJson('t1');
      });
      await go(tester, 'nav-today');
      await tester.tap(find.byKey(const Key('today-task-t1')));
      await tester.pumpAndSettle();
      expect(find.text('ZK-7'), findsOneWidget);
      final before = app.api.calls.where((c) => c == 'GET /api/today').length;
      app.work.today = todayJson(today: <Map<String, dynamic>>[todayTask('t1', 'جهّز العرض'), todayTask('t5', 'مهمة وصلت')]);
      expectBackArrow(tester, 'task-back');
      await tapKey(tester, 'task-back');
      await tester.pumpAndSettle();
      expect(app.api.calls.where((c) => c == 'GET /api/today').length, greaterThan(before));
      expect(find.byKey(const Key('today-task-t5')), findsOneWidget);
    });
  });

  testWidgets('a session the site ended (401) while reading the day sends the person to sign in', (tester) async {
    await openApp(tester, setUp: (w) => w.todayFailure = failureOf(401, '{"error":"unauthorized"}'));
    await go(tester, 'nav-today');
    expect(find.byKey(const Key('nav-bar')), findsNothing);
    expect(find.byType(FilledButton), findsOneWidget, reason: 'the sign-in screen has the one button');
  });
}
