import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/chat/ui/conversation_screen.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/work/ui/work_widgets.dart' show toast;

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';

/// Step 7i: in a conversation a toast floats above the composer and above «للأحدث», never over them, and both stay where they stood. Material floats a
/// page's toast at the foot of the page's BODY, and the composer stood in the body, so every toast covered it. The composer is now the page's own
/// foot (`bottomNavigationBar`) and «للأحدث» its round button, in a place of its own. A phone 400 x 800 unless a test says otherwise.
List<Map<String, dynamic>> longChat() => <Map<String, dynamic>>[
      for (var i = 0; i < 40; i++) msg('l$i', body: 'رسالة رقم $i من محادثة طويلة', mine: i.isOdd, status: i.isOdd ? 'read' : null, at: DateTime.utc(2026, 12, 12, 6, i).toIso8601String()),
    ];

Future<void> openDm(WidgetTester tester, {Size size = const Size(400, 800)}) async {
  final api = FakeApi(signedIn: true);
  final server = FakeChatServer(api);
  server.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة', unread: 3, lastBody: 'كيفك؟', at: '2026-12-12T08:00:00.000Z')];
  server.messages['dm1'] = longChat();
  server.header('dm1');
  final r = rig(api: api);
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey<String>('dm1')));
  await tester.pumpAndSettle();
}

Rect toastPill(WidgetTester tester) => tester.getRect(find.descendant(of: find.byType(SnackBar), matching: find.byType(Material)).first);

Rect composer(WidgetTester tester) => tester.getRect(find.byKey(const Key('composer-pill')));

void say(WidgetTester tester, String text) => toast(tester.element(find.byType(ConversationScreen)), text);

Future<void> scrollFarUp(WidgetTester tester) async {
  await tester.drag(find.byKey(const Key('messages')), const Offset(0, 900));
  await tester.pumpAndSettle();
}

List<String> toastWords(WidgetTester tester) => <String>[
      for (final e in find.descendant(of: find.byType(SnackBar), matching: find.byType(Text)).evaluate()) (e.widget as Text).data ?? '',
    ];

void main() {
  testWidgets('a toast floats above the composer, which stays where it stood', (tester) async {
    await openDm(tester);
    final before = composer(tester);
    say(tester, 'x');
    await tester.pumpAndSettle();
    final pill = toastPill(tester);
    expect(composer(tester), before, reason: 'the composer does not move');
    expect(pill.overlaps(before), isFalse, reason: 'the toast never covers the composer');
    expect(pill.bottom, lessThanOrEqualTo(before.top), reason: 'it floats above it');
  });

  testWidgets('with the keyboard up the toast floats above the composer, which stands on the keyboard', (tester) async {
    await openDm(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 500);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    final before = composer(tester);
    expect(before.bottom, lessThanOrEqualTo(800 - 250 + 0.5), reason: 'the composer is above the keyboard (250 points of the 800)');
    say(tester, 'x');
    await tester.pumpAndSettle();
    final pill = toastPill(tester);
    expect(composer(tester), before);
    expect(pill.overlaps(before), isFalse);
    expect(pill.bottom, lessThanOrEqualTo(before.top));
  });

  testWidgets('with a home indicator and the keyboard up the composer stands on the keyboard, with no gap of the indicator over it', (tester) async {
    await openDm(tester);
    // as a phone reports it: the keyboard covers the indicator, so `padding` is 0 while `viewPadding` keeps it
    tester.view.viewPadding = const FakeViewPadding(bottom: 48);
    tester.view.padding = FakeViewPadding.zero;
    tester.view.viewInsets = const FakeViewPadding(bottom: 500);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(composer(tester).bottom, greaterThan(800 - 250 - 20), reason: 'it stands right on the keyboard (250 points of the 800), the indicator is under the keyboard');
    expect(composer(tester).bottom, lessThanOrEqualTo(800 - 250 + 0.5));
  });

  testWidgets('«للأحدث» stays where it stood, and a toast floats above it and above the composer', (tester) async {
    await openDm(tester);
    await scrollFarUp(tester);
    final jump = tester.getRect(find.byKey(const Key('to-newest')));
    final before = composer(tester);
    // measured after step 8d (the site's composer: a hairline, 8 above the field, 44 high): 12 from the end of the line (the left in Arabic), its foot 16 above the composer's field
    expect(jump, rectMoreOrLessEquals(const Rect.fromLTRB(12, 678, 56, 722), epsilon: 0.5));
    say(tester, 'x');
    await tester.pumpAndSettle();
    final pill = toastPill(tester);
    expect(tester.getRect(find.byKey(const Key('to-newest'))), jump, reason: '«للأحدث» does not move');
    expect(pill.overlaps(jump), isFalse, reason: 'the toast never covers «للأحدث»');
    expect(pill.bottom, lessThanOrEqualTo(jump.top), reason: 'it floats above it');
    expect(composer(tester), before);
  });

  testWidgets('«للأحدث» comes and goes in its place without moving the composer', (tester) async {
    await openDm(tester);
    final before = composer(tester);
    expect(find.byKey(const Key('to-newest')), findsNothing);
    await scrollFarUp(tester);
    expect(find.byKey(const Key('to-newest')), findsOneWidget);
    expect(composer(tester), before);
    await tester.tap(find.byKey(const Key('to-newest')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('to-newest')), findsNothing, reason: 'back at the newest message it leaves');
    expect(composer(tester), before);
  });

  testWidgets('a newer word takes the place of the one on screen (two did not stand at once)', (tester) async {
    await openDm(tester);
    say(tester, 'first');
    await tester.pumpAndSettle();
    say(tester, 'second');
    await tester.pumpAndSettle();
    expect(toastWords(tester), <String>['second']);
  });

  testWidgets('what the composer says (the mic held for too short) floats above the composer too, in one toast at a time', (tester) async {
    await openDm(tester);
    final before = composer(tester);
    final g = await tester.startGesture(tester.getCenter(find.byKey(const Key('composer-mic'))));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await g.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(tr('appshell.chat.rec.short')), findsOneWidget);
    say(tester, 'second');
    await tester.pumpAndSettle();
    expect(toastWords(tester), <String>['second'], reason: 'the composer\'s word was replaced, not queued behind');
    expect(toastPill(tester).bottom, lessThanOrEqualTo(before.top));
  });
}
