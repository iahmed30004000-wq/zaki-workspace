import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/desktop/layout/columns.dart';
import 'package:zaki_workspace/src/desktop/layout/desktop_row.dart';
import 'package:zaki_workspace/src/desktop/layout/location.dart';
import 'package:zaki_workspace/src/desktop/window_controls.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';

import 'golden/desktop_test.dart' show asDesktop;
import 'golden/support/tour.dart';

void main() {
  group('the plan of the columns (pure)', () {
    test('a window narrower than rail + pictures + pane is one column', () {
      expect(planOf(Cols.singleBelow - 1).three, isFalse);
      expect(planOf(520).three, isFalse);
    });

    test('just wide enough: three columns, the chats column as pictures only, the pane keeps its room', () {
      final p = planOf(Cols.singleBelow);
      expect(p.three, isTrue);
      expect(p.picturesOnly, isTrue);
      expect(p.chats, Cols.pictures);
      expect(p.paneOf(Cols.singleBelow), Cols.paneMin);
    });

    test('wide: the chats column is the person\'s width inside its limits; the default is 340', () {
      expect(planOf(1200).chats, Cols.chatsDefault);
      expect(planOf(1400, wanted: 420).chats, 420);
      expect(planOf(1400, wanted: 900).chats, Cols.chatsMax);
      expect(planOf(1400, wanted: 200).chats, Cols.chatsMin, reason: 'between the snap point and the minimum it is the minimum');
      expect(planOf(1400, wanted: 100).picturesOnly, isTrue, reason: 'dragged to the far side it lets go');
    });

    test('a list that would squeeze the pane folds to pictures first (the pane is never under its minimum)', () {
      for (var w = Cols.singleBelow.toInt(); w < 2000; w += 7) {
        final p = planOf(w.toDouble(), wanted: 480);
        if (p.three) expect(p.paneOf(w.toDouble()), greaterThanOrEqualTo(Cols.paneMin), reason: 'at $w');
      }
      expect(planOf(900, wanted: 480).picturesOnly, isTrue);
      expect(planOf(1100, wanted: 480).picturesOnly, isFalse);
    });

    test('the info panel\'s room: the list gives way to it before the pane does', () {
      expect(planOf(1100).picturesOnly, isFalse);
      expect(planOf(1100, reserve: 340).picturesOnly, isTrue);
      expect(planOf(1500, reserve: 340).picturesOnly, isFalse);
    });

    test('the chat a path opens', () {
      expect(chatIdOfPath('/chat/abc123'), 'abc123');
      expect(chatIdOfPath('/chat/abc123/info'), 'abc123');
      expect(chatIdOfPath('/'), isNull);
      expect(chatIdOfPath('/tasks'), isNull);
      expect(chatIdOfPath('/chats/abc'), isNull);
    });
  });

  group('the three columns on screen', () {
    Future<Tour> open(WidgetTester tester, {double width = 1100, bool signedIn = true, double? height}) async {
      asDesktop(tester, size: Size(width, height ?? 720));
      return openTour(tester, signedIn: signedIn, extra: [ownTitleBarProvider.overrideWithValue(true), desktopFrameProvider.overrideWithValue(true)]);
    }

    testWidgets('a wide window: the folders rail, the chats with their names, and an empty pane that asks for a chat', (tester) async {
      await open(tester);
      expect(find.byKey(const Key('folders-rail')), findsOneWidget);
      expect(find.byKey(const Key('chats-column')), findsOneWidget);
      expect(find.byKey(const Key('empty-pane')), findsOneWidget);
      expect(find.text(tr('desktop.pane.pick')), findsOneWidget);
      expect(find.byKey(const Key('desk-search')), findsOneWidget);
      expect(find.text('سارة'), findsOneWidget);
      expect(tester.getSize(find.byKey(const Key('folders-rail'))).width, Cols.rail);
      expect(tester.getSize(find.byKey(const Key('chats-column'))).width, Cols.chatsDefault);
      // the rail's folders, with the blue counters of what waits
      expect(find.byKey(const Key('rail-all')), findsOneWidget);
      expect(find.byKey(const Key('rail-unread')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('rail-unread')), matching: find.byKey(const Key('rail-count'))), findsOneWidget);
      expect(find.byKey(const Key('rail-edit')), findsOneWidget);
      // the bar of the places is not in the pane
      expect(find.byKey(const Key('nav-bar')), findsNothing);
    });

    testWidgets('a click on a chat opens it in the pane and marks the row; a folder narrows the list', (tester) async {
      await open(tester);
      await tester.tap(find.byKey(const ValueKey<String>('dm1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('messages')), findsOneWidget, reason: 'the conversation is in the pane');
      expect(find.byKey(const Key('empty-pane')), findsNothing);
      expect(find.byWidgetPredicate((w) => w is DesktopChatRow && w.row.id == 'dm1' && w.selected), findsOneWidget, reason: 'the open chat stays marked in the list beside it');
      expect(find.byWidgetPredicate((w) => w is DesktopChatRow && w.row.id == 'dm2' && w.selected), findsNothing);
      // the folder «unread»: only chats with something waiting
      await tester.tap(find.byKey(const Key('rail-unread')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('dm2')), findsNothing);
      expect(find.byKey(const ValueKey<String>('g2')), findsOneWidget);
      await tester.tap(find.byKey(const Key('rail-all')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('dm2')), findsOneWidget);
    });

    testWidgets('the divider widens the chats column, letting go keeps it; dragged to the far side it becomes pictures only', (tester) async {
      await open(tester, width: 1300);
      await tester.drag(find.byKey(const Key('columns-divider')), const Offset(80, 0));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byKey(const Key('chats-column'))).width, closeTo(Cols.chatsDefault + 80, 24), reason: 'the drag\'s first pixels are the touch slop');
      await tester.drag(find.byKey(const Key('columns-divider')), const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byKey(const Key('chats-column'))).width, Cols.pictures);
      expect(find.byKey(const Key('desk-search')), findsNothing, reason: 'pictures only: no search field, no words');
      expect(find.text('سارة'), findsNothing);
      expect(find.byKey(const ValueKey<String>('dm1')), findsOneWidget);
    });

    testWidgets('a narrower window folds the list to pictures', (tester) async {
      await open(tester, width: 800);
      expect(tester.getSize(find.byKey(const Key('chats-column'))).width, Cols.pictures);
      expect(find.byKey(const Key('folders-rail')), findsOneWidget);
    });

    testWidgets('narrower still, it is ONE column beside the rail: the list alone, then the chat with an arrow (and the count) back to the list', (tester) async {
      await open(tester, width: 520);
      expect(find.byKey(const Key('folders-rail')), findsOneWidget, reason: 'the rail stays (picture 70)');
      expect(tester.getSize(find.byKey(const Key('chats-column'))).width, 520 - Cols.rail);
      expect(find.byKey(const Key('empty-pane')), findsNothing);
      await tester.tap(find.byKey(const ValueKey<String>('dm1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('chats-column')), findsNothing, reason: 'the chat takes the room (picture 69)');
      expect(find.byKey(const Key('messages')), findsOneWidget);
      expect(find.byKey(const Key('conv-back-count')), findsOneWidget, reason: 'the arrow says how many chats wait');
      await tester.tap(find.byKey(const Key('conv-back')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('chats-column')), findsOneWidget);
    });

    testWidgets('nobody signed in: the door, never the columns', (tester) async {
      await open(tester, signedIn: false);
      expect(find.byKey(const Key('folders-rail')), findsNothing);
      expect(find.byKey(const Key('identifier')), findsOneWidget);
    });
  });
}
