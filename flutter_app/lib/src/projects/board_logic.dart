import 'projects_models.dart';

/// The board's own rules, pure — the same answers the site's board gives (`src/components/board-view.tsx`, `moveTask`): a card's place in a column is its index among
/// the OTHER cards of that column, and dropping on a column without a card means its end.
class BoardLogic {
  const BoardLogic._();

  /// The cards of one column, in the board's order.
  static List<BoardCard> column(List<BoardCard> cards, String columnId) => <BoardCard>[for (final c in cards) if (c.columnId == columnId) c];

  /// The board after a card moved into [toColumn] at [index] among that column's other cards (clamped; null = the end). The order of the list IS the order on screen, so a move
  /// is drawn at once and a refused move is undone by putting the old list back. [done]: whether [toColumn] is the board's «منتهي» (a card entering it is drawn finished,
  /// leaving it open — as the site writes it).
  static List<BoardCard> moved(List<BoardCard> cards, String cardId, String toColumn, int? index, {required bool done}) {
    final i = cards.indexWhere((c) => c.id == cardId);
    if (i < 0) return cards;
    final card = cards[i];
    final rest = <BoardCard>[for (final c in cards) if (c.id != cardId) c];
    final others = <BoardCard>[for (final c in rest) if (c.columnId == toColumn) c];
    final at = (index ?? others.length).clamp(0, others.length);
    final placed = card.copyWith(columnId: toColumn, completed: done ? true : (card.columnId != toColumn ? false : card.completed));
    if (at < others.length) {
      rest.insert(rest.indexWhere((c) => c.id == others[at].id), placed);
    } else if (others.isNotEmpty) {
      rest.insert(rest.indexWhere((c) => c.id == others.last.id) + 1, placed);
    } else {
      rest.add(placed);
    }
    return rest;
  }

  /// The index to send the site for a card dropped on the [overIndex]-th visible card of a column (its index among the others).
  static int? dropIndex(List<BoardCard> cards, String cardId, String toColumn, int? overIndex) {
    if (overIndex == null) return null;
    final others = column(cards, toColumn).where((c) => c.id != cardId).length;
    return overIndex.clamp(0, others);
  }
}
