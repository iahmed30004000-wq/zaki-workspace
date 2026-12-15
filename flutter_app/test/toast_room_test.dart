import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/chat/ui/chat_list_screen.dart';
import 'package:zaki_workspace/src/home/home_screen.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart' show failureOf;
import 'package:zaki_workspace/src/shell/nav_shell.dart' show roomForPlaceButton;
import 'package:zaki_workspace/src/shell/router.dart';
import 'package:zaki_workspace/src/theme/palettes.g.dart' show themeOf;
import 'package:zaki_workspace/src/theme/zk_theme.dart';
import 'package:zaki_workspace/src/work/ui/my_work_screen.dart';
import 'package:zaki_workspace/src/work/ui/task_screen.dart';
import 'package:zaki_workspace/src/work/ui/work_widgets.dart' show toast;
import 'package:zaki_workspace/src/work/work_state.dart' show todayProvider;

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';
import 'support/work_fixtures.dart';

/// Step 7h: on the four places of the bar a toast floats above the place's round button and above the bar, never over them, and the button
/// stays where it was. Material showed a place's toast in the bar's frame, which did not know the place's button: on «اليوم» it covered 43 of
/// the 56 points of «مهمة جديدة» after every tick. The button now stands in the frame's own floating place (`NavShell`). A phone 392 x 850
/// unless a test says otherwise.
Future<FakeWorkServer> openApp(WidgetTester tester, {Size size = const Size(392, 850), FakeAuthenticator? auth}) async {
  final api = FakeApi(signedIn: true);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة', unread: 2)];
  // «رسالة جديدة» lists one colleague, and the private chat with him opens
  chat.directory = <Map<String, dynamic>>[
    <String, dynamic>{'userId': 'u2', 'role': 'MEMBER', 'user': <String, dynamic>{'id': 'u2', 'name': 'خالد', 'jobTitle': 'محاسب', 'avatarUrl': null}},
  ];
  chat.messages['dm-u2'] = <Map<String, dynamic>>[];
  chat.header('dm-u2', title: 'خالد');
  final work = FakeWorkServer(api);
  work.today = todayJson(today: <Map<String, dynamic>>[todayTask('b', 'اتصل بالمورّد'), todayTask('d', 'أرسل العرض')], quickAdd: quickAddJson());
  work.sheets['b'] = sheetJson('b');
  work.sheets['d'] = sheetJson('d');
  final r = rig(api: api, auth: auth);
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
  return work;
}

Future<void> go(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

GoRouter router(WidgetTester tester) => ProviderScope.containerOf(tester.element(find.byType(ZakiApp))).read(routerProvider);

Rect toastPill(WidgetTester tester) => tester.getRect(find.descendant(of: find.byType(SnackBar), matching: find.byType(Material)).first);

Rect bar(WidgetTester tester) => tester.getRect(find.byKey(const Key('nav-bar')));

/// [button] 16 from the end (the left in Arabic) and 16 above the bar, as the places drew it before.
void expectInItsPlace(WidgetTester tester, Rect button) {
  expect(button.left, moreOrLessEquals(16, epsilon: 0.5), reason: '16 from the end of the line');
  expect(button.bottom, moreOrLessEquals(bar(tester).top - 16, epsilon: 0.5), reason: '16 above the bar');
}

/// The words of the toasts on screen.
List<String> toastWords(WidgetTester tester) => <String>[
      for (final e in find.descendant(of: find.byType(SnackBar), matching: find.byType(Text)).evaluate()) (e.widget as Text).data ?? '',
    ];

/// The phone's lock prompt, answered when the test says.
class SlowAuth extends FakeAuthenticator {
  final Completer<bool> answer = Completer<bool>();
  @override
  Future<bool> authenticate(String reason) => answer.future;
}

void main() {
  testWidgets('«اليوم»: after a tick the toast floats above «مهمة جديدة», which stays where it was, and above the bar', (tester) async {
    await openApp(tester);
    await go(tester, 'nav-today');
    final before = tester.getRect(find.byKey(const Key('today-new-task')));
    expectInItsPlace(tester, before);
    await tester.tap(find.byKey(const Key('tick-b')));
    await tester.pumpAndSettle();
    expect(find.text(tr('today.done_toast')), findsOneWidget);
    final pill = toastPill(tester);
    final button = tester.getRect(find.byKey(const Key('today-new-task')));
    expect(button, before, reason: 'the button does not move');
    expect(pill.overlaps(button), isFalse, reason: 'the toast never covers «مهمة جديدة»');
    expect(pill.bottom, lessThanOrEqualTo(button.top), reason: 'it floats above it');
    expect(pill.bottom, lessThanOrEqualTo(bar(tester).top), reason: 'and above the bar');
  });

  testWidgets('the chat list: a toast floats above «جديد», which stays where it was, and above the bar', (tester) async {
    await openApp(tester);
    final before = tester.getRect(find.byKey(const Key('new-chat')));
    expectInItsPlace(tester, before);
    toast(tester.element(find.byType(ChatListScreen)), 'x');
    await tester.pumpAndSettle();
    final pill = toastPill(tester);
    final button = tester.getRect(find.byKey(const Key('new-chat')));
    expect(button, before, reason: 'the button does not move');
    expect(pill.overlaps(button), isFalse, reason: 'the toast never covers «جديد»');
    expect(pill.bottom, lessThanOrEqualTo(button.top), reason: 'it floats above it');
  });

  testWidgets('«مهامي» and «المزيد», which have no round button: a toast floats above the bar, never behind it', (tester) async {
    await openApp(tester);
    await go(tester, 'nav-tasks');
    toast(tester.element(find.byType(MyWorkScreen)), 'x');
    await tester.pumpAndSettle();
    expect(toastPill(tester).bottom, lessThanOrEqualTo(bar(tester).top), reason: '«مهامي»');
    ScaffoldMessenger.of(tester.element(find.byType(MyWorkScreen))).hideCurrentSnackBar();
    await tester.pumpAndSettle();
    await go(tester, 'nav-me');
    toast(tester.element(find.byType(HomeScreen)), 'y');
    await tester.pumpAndSettle();
    expect(toastPill(tester).bottom, lessThanOrEqualTo(bar(tester).top), reason: '«المزيد»');
  });

  testWidgets('with the keyboard up, «جديد» stands where it stood before step 7h', (tester) async {
    await openApp(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 600);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    // measured on main before the step: 478 to 534, 16 from the end
    expect(tester.getRect(find.byKey(const Key('new-chat'))), rectMoreOrLessEquals(const Rect.fromLTRB(16, 478, 72, 534), epsilon: 0.5));
  });

  // ── the independent review of step 7h ─────────────────────────────────────────────────────────────────────────────────

  testWidgets('a toast a page over a place sent, then the place\'s own: one toast, the newest (two stood at once, the old one over the new)', (tester) async {
    await openApp(tester);
    // «مهامي»: a task opened over it says something, the person comes back, then «مهامي» says something
    await go(tester, 'nav-tasks');
    unawaited(router(tester).push('/task/b'));
    await tester.pumpAndSettle();
    toast(tester.element(find.byType(TaskScreen)), 'task-word');
    await tester.pumpAndSettle();
    router(tester).pop();
    await tester.pumpAndSettle();
    expect(toastWords(tester), <String>['task-word'], reason: 'carried back to the place');
    toast(tester.element(find.byType(MyWorkScreen)), 'place-word');
    await tester.pumpAndSettle();
    expect(toastWords(tester), <String>['place-word'], reason: '«مهامي»: the newest word replaces the one still on screen');
    // «اليوم»: the same, and the place's word is a tick's
    await go(tester, 'nav-today');
    unawaited(router(tester).push('/task/b'));
    await tester.pumpAndSettle();
    toast(tester.element(find.byType(TaskScreen)), 'task-word');
    await tester.pumpAndSettle();
    router(tester).pop();
    await tester.pumpAndSettle();
    // (the first row's tick: the carried toast floats over the foot of the list, as every toast does for its four seconds)
    await tester.tap(find.byKey(const Key('tick-b')));
    await tester.pumpAndSettle();
    expect(toastWords(tester), <String>[tr('today.done_toast')], reason: '«اليوم»: one toast, the tick\'s');
  });

  testWidgets('a toast a page over a place sent floats, once the person is back, above the place\'s round button (it covered it)', (tester) async {
    await openApp(tester);
    // «اليوم»: a task opened from the day says something, the person comes back
    await go(tester, 'nav-today');
    final add = tester.getRect(find.byKey(const Key('today-new-task')));
    await tester.tap(find.byKey(const Key('today-task-b')));
    await tester.pumpAndSettle();
    toast(tester.element(find.byType(TaskScreen)), 'task-word');
    await tester.pumpAndSettle();
    router(tester).pop();
    await tester.pumpAndSettle();
    expect(find.byType(TaskScreen), findsNothing);
    var pill = toastPill(tester);
    expect(pill.overlaps(add), isFalse, reason: 'it never covers «مهمة جديدة»');
    expect(pill.bottom, lessThanOrEqualTo(add.top), reason: 'it floats above it');
    ScaffoldMessenger.of(tester.element(find.byKey(const Key('nav-bar')))).clearSnackBars();
    await tester.pumpAndSettle();
    // the chat list: «المزيد» opened from the list's «⋮» says something, the person comes back
    await go(tester, 'nav-chat');
    final fresh = tester.getRect(find.byKey(const Key('new-chat')));
    await go(tester, 'open-me');
    toast(tester.element(find.byType(HomeScreen)), 'more-word');
    await tester.pumpAndSettle();
    router(tester).pop();
    await tester.pumpAndSettle();
    pill = toastPill(tester);
    expect(pill.overlaps(fresh), isFalse, reason: 'it never covers «جديد»');
    expect(pill.bottom, lessThanOrEqualTo(fresh.top), reason: 'it floats above it');
  });

  testWidgets('a toast sent while a page covers the places is said on that page at once, and goes in its time (it waited for the person to come back)', (tester) async {
    final work = await openApp(tester);
    await go(tester, 'nav-today');
    // a tick on a slow network, and a task opened before the site answers
    work.hold = Completer<void>();
    await tester.tap(find.byKey(const Key('tick-b')));
    await tester.pump();
    unawaited(router(tester).push('/task/d'));
    await tester.pumpAndSettle();
    work.hold!.complete();
    work.hold = null;
    await tester.pumpAndSettle();
    expect(toastWords(tester), <String>[tr('today.done_toast')], reason: 'said on the page the person is on');
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing, reason: 'gone in its four seconds');
    router(tester).pop();
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing, reason: 'nothing old waits for the person on «اليوم»');
  });

  testWidgets('«المزيد»\'s lock: its word is still said when the places are gone by the time the phone answers', (tester) async {
    final auth = SlowAuth();
    await openApp(tester, auth: auth);
    await go(tester, 'nav-me');
    await tester.scrollUntilVisible(find.byKey(const Key('lock-switch')), 300);
    await tester.drag(find.byType(ListView).first, const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('lock-switch')));
    await tester.pump();
    // while the phone asks, the person is taken to a page outside the four places (a notification, a link)
    router(tester).go('/files');
    await tester.pumpAndSettle();
    auth.answer.complete(false);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'the toast went to a messenger that died with the places');
    expect(toastWords(tester), <String>[tr('applock.unavailable')]);
  });

  testWidgets('«المزيد»\'s lock: its word replaces a toast already on screen at once, as every word of the places does', (tester) async {
    final auth = SlowAuth();
    await openApp(tester, auth: auth);
    await go(tester, 'nav-me');
    await tester.scrollUntilVisible(find.byKey(const Key('lock-switch')), 300);
    await tester.drag(find.byType(ListView).first, const Offset(0, -200));
    await tester.pumpAndSettle();
    toast(tester.element(find.byType(HomeScreen)), 'older');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('lock-switch')));
    await tester.pump();
    auth.answer.complete(false);
    await tester.pumpAndSettle();
    expect(toastWords(tester), <String>[tr('applock.unavailable')], reason: 'not queued behind the older word for its four seconds');
  });

  for (final keyboard in <double>[230, 260]) {
    testWidgets('a phone lying down, the keyboard up ($keyboard): the toast stays on the screen; «جديد» steps aside and comes back with the keyboard down', (tester) async {
      await openApp(tester, size: const Size(800, 360));
      final button = tester.getRect(find.byKey(const Key('new-chat')));
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard * 2);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      toast(tester.element(find.byType(ChatListScreen)), 'x');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Material: a floating toast presented off screen');
      final pill = toastPill(tester);
      expect(pill.top, greaterThanOrEqualTo(0), reason: 'on the screen');
      expect(pill.bottom, lessThanOrEqualTo(360 - keyboard), reason: 'above the keyboard');
      expect(find.byKey(const Key('new-chat')), findsNothing, reason: 'no room above the keyboard for it and a toast');
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byKey(const Key('new-chat'))), button, reason: 'back in its place');
    });
  }

  testWidgets('a round button that stepped aside takes no focus: a keyboard or a switch moving through the screen never lands on it', (tester) async {
    await openApp(tester, size: const Size(800, 360));
    await go(tester, 'chat-search-toggle');
    tester.view.viewInsets = const FakeViewPadding(bottom: 460);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('new-chat')), findsNothing, reason: 'stepped aside: no room for it and a toast');
    final hidden = find.byKey(const Key('new-chat'), skipOffstage: false).evaluate().single;
    bool inHidden(FocusNode? node) {
      var found = false;
      final context = node?.context;
      if (context == null) return false;
      if (context == hidden) return true;
      context.visitAncestorElements((e) => !(found = e == hidden));
      return found;
    }

    for (var step = 1; step <= 20; step++) {
      FocusManager.instance.primaryFocus?.nextFocus();
      await tester.pump();
      expect(inHidden(FocusManager.instance.primaryFocus), isFalse, reason: 'step $step');
    }
  });

  testWidgets('«مهمة جديدة» is kept alive while it steps aside: what it opened still finishes and says so (a phone lying down, the sheet\'s keyboard up)', (tester) async {
    final work = await openApp(tester, size: const Size(800, 360));
    await go(tester, 'nav-today');
    await go(tester, 'today-new-task');
    // the sheet's field brings the keyboard up: no room for «مهمة جديدة» and a toast, so it steps aside; then the keyboard goes down
    tester.view.viewInsets = const FakeViewPadding(bottom: 460);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('today-new-task')), findsNothing, reason: 'out of the floating place');
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('quick-add-field')), 'راجع العقد');
    await tester.tap(find.byKey(const Key('quick-add-send')));
    await tester.pumpAndSettle();
    expect(work.wrote('POST', '/api/tasks').where((w) => w.path == '/api/tasks'), hasLength(1));
    expect(toastWords(tester), <String>[tr('today.quick.added_in', <String, Object?>{'name': 'المبيعات'})], reason: 'the button that opened the sheet is still there to say where the task landed');
  });

  testWidgets('«مهمة جديدة» leaves when the day stops offering the quick add while its sheet is open: the toast still says where the task landed', (tester) async {
    final work = await openApp(tester);
    await go(tester, 'nav-today');
    await go(tester, 'today-new-task');
    // while the person types, a fresh answer of the site closes the day (a refusal): the day offers no quick add, so the button leaves; the sheet stays
    work.todayFailure = failureOf(403, '{"error":"forbidden","message":"section.view_denied"}');
    await ProviderScope.containerOf(tester.element(find.byType(ZakiApp))).read(todayProvider.notifier).refresh();
    await tester.pumpAndSettle();
    work.todayFailure = null;
    expect(find.byKey(const Key('today-new-task'), skipOffstage: false), findsNothing, reason: 'gone, not only stepped aside');
    await tester.enterText(find.byKey(const Key('quick-add-field')), 'راجع العقد');
    await tester.tap(find.byKey(const Key('quick-add-send')));
    await tester.pumpAndSettle();
    expect(work.wrote('POST', '/api/tasks').where((w) => w.path == '/api/tasks'), hasLength(1));
    expect(toastWords(tester), <String>[tr('today.quick.added_in', <String, Object?>{'name': 'المبيعات'})],
        reason: 'the app\'s messenger, taken before the sheet opened, says it (on main the day itself did)');
  });

  testWidgets('a phone lying down with a cutout or its keys on the left: the round button keeps 16 from them, never under them', (tester) async {
    tester.view.padding = const FakeViewPadding(left: 96);
    tester.view.viewPadding = const FakeViewPadding(left: 96);
    await openApp(tester, size: const Size(850, 392));
    // Material's floating place stands 16 from the safe edge; the page's corner stood 16 from the glass, under a cutout
    expect(tester.getRect(find.byKey(const Key('new-chat'))).left, moreOrLessEquals(48 + 16, epsilon: 0.5));
  });

  testWidgets('a toast floats over the row above the round button for its four seconds: a swipe down takes it away (the owner\'s line says so)', (tester) async {
    // the site's bar over the places takes 119 off the top: a window that much taller puts the row, as before, under the toast and above the bar
    await openApp(tester, size: const Size(392, 960));
    await go(tester, 'nav-today');
    toast(tester.element(find.byKey(const Key('today-list'))), 'x');
    await tester.pumpAndSettle();
    final tick = find.byKey(const Key('tick-d'));
    expect(tick.hitTestable(), findsNothing, reason: 'under the toast');
    await tester.fling(find.byType(SnackBar), const Offset(0, 200), 1000);
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    expect(tick.hitTestable(), findsOneWidget, reason: 'the row can be ticked');
  });

  for (final scale in <double>[1, 2]) {
    testWidgets('a toast\'s room is what Material draws: one line and two, at a text size of $scale', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      // the app's theme on an empty page (the places have their own words to fit at a large text size)
      await tester.pumpWidget(MaterialApp(theme: materialThemeOf(themeOf(null)), home: const Scaffold(body: SizedBox.expand())));
      final context = tester.element(find.byType(SizedBox).last);
      for (final lines in <int>[1, 2]) {
        toast(context, lines == 1 ? 'x' : 'x\ny');
        await tester.pumpAndSettle();
        expect(tester.getSize(find.byType(SnackBar)).height, moreOrLessEquals(toastRoom(Theme.of(context), MediaQuery.textScalerOf(context), lines: lines), epsilon: 0.5),
            reason: '$lines line(s)');
      }
    });
  }

  test('the room for a round button: a phone standing has it with the keyboard up; lying down with the keyboard up, none', () {
    final theme = materialThemeOf(themeOf(null));
    MediaQueryData media(Size size, double keyboard) => MediaQueryData(size: size, padding: const EdgeInsets.only(top: 24), viewInsets: EdgeInsets.only(bottom: keyboard));
    expect(roomForPlaceButton(media(const Size(392, 850), 0), theme, 56), isTrue);
    expect(roomForPlaceButton(media(const Size(392, 850), 300), theme, 56), isTrue, reason: '«جديد» stays 16 above the keyboard');
    expect(roomForPlaceButton(media(const Size(320, 568), 260), theme, 56), isTrue, reason: 'a small phone');
    expect(roomForPlaceButton(media(const Size(800, 360), 0), theme, 56), isTrue, reason: 'lying down, no keyboard');
    expect(roomForPlaceButton(media(const Size(800, 360), 230), theme, 56), isFalse, reason: 'lying down, the keyboard up');
  });
}
