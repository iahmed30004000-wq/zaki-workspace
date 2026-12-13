import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/projects/board_logic.dart';
import 'package:zaki_workspace/src/projects/projects_models.dart';
import 'package:zaki_workspace/src/projects/ui/projects_widgets.dart';

import 'support/projects_fixtures.dart';

List<BoardCard> cards() => <BoardCard>[
      BoardCard(cardJson('a', 'أ', 'c1')),
      BoardCard(cardJson('b', 'ب', 'c1')),
      BoardCard(cardJson('c', 'ج', 'c2')),
    ];

String order(List<BoardCard> l) => l.map((c) => '${c.id}@${c.columnId}').join(',');

void main() {
  group('BoardLogic', () {
    test('column keeps the board order', () => expect(BoardLogic.column(cards(), 'c1').map((c) => c.id), <String>['a', 'b']));

    test('a card dropped on a column without an index goes to its end', () => expect(order(BoardLogic.moved(cards(), 'a', 'c2', null, done: false)), 'b@c1,c@c2,a@c2'));

    test('an index is the place among the OTHER cards of the column', () {
      expect(order(BoardLogic.moved(cards(), 'a', 'c2', 0, done: false)), 'b@c1,a@c2,c@c2');
      expect(order(BoardLogic.moved(cards(), 'b', 'c1', 0, done: false)), 'b@c1,a@c1,c@c2');
    });

    test('an empty column takes the card; an index past the end is the end; an unknown card changes nothing', () {
      expect(order(BoardLogic.moved(cards(), 'c', 'c9', 5, done: false)), 'a@c1,b@c1,c@c9');
      expect(order(BoardLogic.moved(cards(), 'a', 'c2', 99, done: false)), 'b@c1,c@c2,a@c2');
      expect(order(BoardLogic.moved(cards(), 'zz', 'c2', 0, done: false)), 'a@c1,b@c1,c@c2');
    });

    test('entering the done column finishes the card, leaving it opens it', () {
      final into = BoardLogic.moved(cards(), 'a', 'c2', null, done: true);
      expect(into.last.completed, isTrue);
      final back = BoardLogic.moved(into, 'a', 'c1', null, done: false);
      expect(back.last.completed, isFalse);
    });

    test('dropIndex counts the other cards only', () {
      expect(BoardLogic.dropIndex(cards(), 'a', 'c1', null), isNull);
      expect(BoardLogic.dropIndex(cards(), 'a', 'c1', 5), 1);
      expect(BoardLogic.dropIndex(cards(), 'a', 'c2', 0), 0);
    });
  });

  group('columnLabel and hexColor', () {
    test('the site\'s English defaults read in Arabic, a name somebody chose stays', () {
      expect(columnLabel('Done'), isNot('Done'));
      expect(columnLabel('In  Progress'), columnLabel('in progress'));
      expect(columnLabel('مرحلة خاصة'), 'مرحلة خاصة');
      expect(columnLabel(null), '');
    });

    test('a server hex becomes a colour, anything else the fallback', () {
      expect(hexColor('#3b82f6', const Color(0xFF000000)), const Color(0xFF3B82F6));
      expect(hexColor('nonsense', const Color(0xFF123456)), const Color(0xFF123456));
      expect(hexColor(null, const Color(0xFF123456)), const Color(0xFF123456));
    });
  });
}
