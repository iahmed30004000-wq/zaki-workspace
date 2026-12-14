import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/chat/ui/chat_list_screen.dart';
import 'package:zaki_workspace/src/home/home_screen.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/work/ui/my_work_screen.dart';
import 'package:zaki_workspace/src/work/ui/work_widgets.dart' show toast;

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';
import 'support/work_fixtures.dart';

/// Step 7h: on the four places of the bar a toast floats above the place's round button and above the bar, never over them, and the button
/// stays where it was. Material showed a place's toast in the bar's frame, which does not know the place's button: on «اليوم» it covered 43 of
/// the 56 points of «مهمة جديدة» after every tick. A phone 392 x 850.
Future<void> openApp(WidgetTester tester) async {
  final api = FakeApi(signedIn: true);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة', unread: 2)];
  final work = FakeWorkServer(api);
  work.today = todayJson(today: <Map<String, dynamic>>[todayTask('b', 'اتصل بالمورّد'), todayTask('d', 'أرسل العرض')], quickAdd: quickAddJson());
  final r = rig(api: api);
  tester.view.physicalSize = const Size(784, 1700);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
}

Future<void> go(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

Rect toastPill(WidgetTester tester) => tester.getRect(find.descendant(of: find.byType(SnackBar), matching: find.byType(Material)).first);

Rect bar(WidgetTester tester) => tester.getRect(find.byKey(const Key('nav-bar')));

/// [button] 16 from the end (the left in Arabic) and 16 above the bar, as the places drew it before.
void expectInItsPlace(WidgetTester tester, Rect button) {
  expect(button.left, moreOrLessEquals(16, epsilon: 0.5), reason: '16 from the end of the line');
  expect(button.bottom, moreOrLessEquals(bar(tester).top - 16, epsilon: 0.5), reason: '16 above the bar');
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

  test('the bar\'s room reaches only the floating place of Material\'s Scaffold: nothing else in the app reads `viewPadding`', () {
    // Flutter reads `viewPadding` in the Scaffold's floating place (what the step wants), in a Scaffold that keeps its bottom under the keyboard
    // (`resizeToAvoidBottomInset: false`), in `SafeArea(maintainBottomViewPadding: true)` and in its bottom bars; inside a place those would
    // count the bar a second time
    final readers = RegExp(r'viewPadding|maintainBottomViewPadding|resizeToAvoidBottomInset|\bNavigationBar\(|BottomNavigationBar\(|CupertinoTabBar\(');
    final found = <String>[
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart') && !f.path.endsWith('nav_shell.dart')))
        for (final (i, line) in f.readAsLinesSync().indexed)
          if (readers.hasMatch(line)) '${f.path}:${i + 1}',
    ];
    expect(found, isEmpty);
  });
}
