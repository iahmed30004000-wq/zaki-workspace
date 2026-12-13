import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../theme/palettes.g.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/task_sheets.dart';
import '../../work/ui/work_widgets.dart';
import '../../work/work_text.dart';
import '../board_logic.dart';
import '../projects_models.dart';
import '../projects_state.dart';
import 'projects_widgets.dart';

/// ONE BOARD (F3): the columns side by side and the cards in them. A long press lifts a card and it drops into any column (over a card: before it; on the column: at the end);
/// the move is drawn at once and sent through the site's move route, and a refusal puts the board back and says why. Every card also has «انقل لمرحلة» in its menu, for a person who
/// does not drag. A tap opens the task.
class BoardScreen extends ConsumerStatefulWidget {
  const BoardScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends ConsumerState<BoardScreen> {
  final ScrollController _sideways = ScrollController();

  BoardController get _ctl => ref.read(boardProvider(widget.id).notifier);

  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => _ctl.refresh()));
  }

  @override
  void dispose() {
    _sideways.dispose();
    super.dispose();
  }

  Future<void> _move(String cardId, String columnId, int? over) async {
    final failure = await _ctl.move(cardId, columnId, over);
    if (!mounted || failure == null) return;
    toast(context, hasWord(failure.key ?? '') ? failure.message : '${tr('board.moveFailed')} · ${failure.message}');
  }

  Future<void> _addCard(BoardColumn column) async {
    final title = await askText(context, title: tr('task.new'), hint: tr('task.title'), confirm: tr('common.add'));
    if (title == null || title.trim().isEmpty || !mounted) return;
    final out = await _ctl.addCard(column.id, title);
    if (mounted && !out.ok) toastFailure(context, out.failure!);
  }

  Future<void> _addColumn() async {
    final name = await askText(context, title: tr('board.addColumn'), hint: tr('board.columnName'), confirm: tr('common.add'));
    if (name == null || name.trim().isEmpty || !mounted) return;
    final out = await _ctl.addColumn(name);
    if (mounted && !out.ok) toastFailure(context, out.failure!);
  }

  /// While a card is held near a side of the screen the columns scroll under it.
  void _edgeScroll(Offset at) {
    if (!_sideways.hasClients) return;
    final width = MediaQuery.of(context).size.width;
    const edge = 56.0;
    final p = _sideways.position;
    if (at.dx < edge) {
      _sideways.jumpTo((p.pixels - 14).clamp(p.minScrollExtent, p.maxScrollExtent));
    } else if (at.dx > width - edge) {
      _sideways.jumpTo((p.pixels + 14).clamp(p.minScrollExtent, p.maxScrollExtent));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(boardProvider(widget.id));
    final c = ref.zk;
    final b = state.data;
    return Scaffold(
      appBar: AppBar(
        leading: backButton(context, const Key('board-back'), () => context.canPop() ? context.pop() : context.go('/projects')),
        title: Text(b?.name ?? ''),
        actions: <Widget>[if (b != null && b.canEdit) IconButton(key: const Key('column-new'), tooltip: tr('board.addColumn'), icon: const Icon(Icons.view_column_outlined), onPressed: _addColumn)],
      ),
      body: state.closed
          ? CenterNote(state.failure?.status == 404 ? tr('board.not_found') : tr('section.view_denied'))
          : b == null
              ? (state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => _ctl.refresh()) : CenterNote(tr('chath.loading')))
              : Column(children: <Widget>[
                  if (state.failure != null && state.failure!.offline) QuietBar(state.failure!.message),
                  Expanded(child: b.columns.isEmpty ? CenterNote(tr('board.no_columns')) : _columns(b, c)),
                ]),
    );
  }

  Widget _columns(BoardAnswer b, ZkColors c) {
    final width = (MediaQuery.of(context).size.width * 0.78).clamp(240.0, 340.0);
    return ListView.builder(
      key: const Key('board-columns'),
      controller: _sideways,
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.all(8),
      itemCount: b.columns.length,
      itemBuilder: (context, i) {
        final col = b.columns[i];
        final cards = BoardLogic.column(b.cards, col.id);
        return SizedBox(
          width: width,
          child: _Column(
            column: col,
            cards: cards,
            allColumns: b.columns,
            canEdit: b.canEdit,
            onDrop: (cardId, over) => _move(cardId, col.id, over),
            onMoveTo: (cardId, to) => _move(cardId, to, null),
            onAdd: () => _addCard(col),
            onOpen: (id) => context.push('/task/$id'),
            onDragUpdate: _edgeScroll,
          ),
        );
      },
    );
  }
}

class _Column extends ConsumerWidget {
  const _Column({required this.column, required this.cards, required this.allColumns, required this.canEdit, required this.onDrop, required this.onMoveTo, required this.onAdd, required this.onOpen, required this.onDragUpdate});
  final BoardColumn column;
  final List<BoardCard> cards;
  final List<BoardColumn> allColumns;
  final bool canEdit;
  final void Function(String cardId, int? overIndex) onDrop;
  final void Function(String cardId, String toColumn) onMoveTo;
  final VoidCallback onAdd;
  final void Function(String taskId) onOpen;
  final void Function(Offset at) onDragUpdate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final tone = hexColor(column.color, c.fgMuted);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: DragTarget<String>(
        key: Key('column-${column.id}'),
        onWillAcceptWithDetails: (_) => canEdit,
        onAcceptWithDetails: (d) => onDrop(d.data, null),
        builder: (context, candidates, _) => Container(
          decoration: BoxDecoration(color: candidates.isNotEmpty ? c.selectedRow : c.surface1, borderRadius: BorderRadius.circular(10), border: Border.all(color: c.border, width: 0.5)),
          child: Column(children: <Widget>[
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 4, 6),
              child: Row(children: <Widget>[
                Container(width: 8, height: 8, decoration: BoxDecoration(color: tone, shape: BoxShape.circle)),
                const SizedBox(width: 8),
                Expanded(child: Text(columnLabel(column.name), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fg))),
                Text('${cards.length}', key: Key('column-count-${column.id}'), style: TextStyle(fontSize: 12, color: c.fgMuted)),
                if (canEdit) IconButton(key: Key('card-new-${column.id}'), tooltip: tr('task.new'), icon: const Icon(Icons.add, size: 20), onPressed: onAdd),
              ]),
            ),
            Expanded(
              child: cards.isEmpty
                  ? Center(child: Text(tr('board.dropHere'), style: TextStyle(fontSize: 12, color: c.fgMuted)))
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
                      itemCount: cards.length,
                      itemBuilder: (context, i) => _CardSlot(
                        card: cards[i],
                        columns: allColumns,
                        canEdit: canEdit,
                        onDropBefore: (cardId) => onDrop(cardId, i),
                        onMoveTo: (to) => onMoveTo(cards[i].id, to),
                        onOpen: () => onOpen(cards[i].id),
                        onDragUpdate: onDragUpdate,
                      ),
                    ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// A card and the place just before it: a card dropped on it goes in front of it.
class _CardSlot extends ConsumerWidget {
  const _CardSlot({required this.card, required this.columns, required this.canEdit, required this.onDropBefore, required this.onMoveTo, required this.onOpen, required this.onDragUpdate});
  final BoardCard card;
  final List<BoardColumn> columns;
  final bool canEdit;
  final void Function(String cardId) onDropBefore;
  final void Function(String toColumn) onMoveTo;
  final VoidCallback onOpen;
  final void Function(Offset at) onDragUpdate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final body = _CardBody(card: card, columns: columns, canEdit: canEdit, onMoveTo: onMoveTo, onOpen: onOpen);
    if (!canEdit) return body;
    return DragTarget<String>(
      onWillAcceptWithDetails: (d) => d.data != card.id,
      onAcceptWithDetails: (d) => onDropBefore(d.data),
      builder: (context, candidates, _) => Column(children: <Widget>[
        if (candidates.isNotEmpty) Container(height: 3, margin: const EdgeInsets.only(bottom: 4), decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(2))),
        LongPressDraggable<String>(
          key: Key('drag-${card.id}'),
          data: card.id,
          onDragUpdate: (d) => onDragUpdate(d.globalPosition),
          feedback: Material(color: Colors.transparent, child: SizedBox(width: 260, child: Opacity(opacity: 0.92, child: _CardBody(card: card, columns: columns, canEdit: false, onMoveTo: (_) {}, onOpen: () {})))),
          childWhenDragging: Opacity(opacity: 0.3, child: body),
          child: body,
        ),
      ]),
    );
  }
}

class _CardBody extends ConsumerWidget {
  const _CardBody({required this.card, required this.columns, required this.canEdit, required this.onMoveTo, required this.onOpen});
  final BoardCard card;
  final List<BoardColumn> columns;
  final bool canEdit;
  final void Function(String toColumn) onMoveTo;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final due = card.completed ? null : dueChipOf(card.dueDate);
    final who = card.assigneeNames.isNotEmpty ? card.assigneeNames.join(' · ') : (card.assigneeName ?? tr('list.unassigned'));
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: c.surface,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          key: Key('card-${card.id}'),
          borderRadius: BorderRadius.circular(8),
          onTap: onOpen,
          child: Container(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: c.border, width: 0.5)),
            padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 4, 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                  Text(card.title, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: card.completed ? c.fgMuted : c.fg, decoration: card.completed ? TextDecoration.lineThrough : null)),
                  const SizedBox(height: 4),
                  Wrap(spacing: 8, runSpacing: 2, children: <Widget>[
                    Text(who, style: TextStyle(fontSize: 11, color: c.fgMuted)),
                    if (due != null) Text(due.label, style: TextStyle(fontSize: 11, color: due.late ? c.danger : c.fgMuted)),
                    if (card.stepsTotal > 0) Text('${card.stepsDone}/${card.stepsTotal}', style: TextStyle(fontSize: 11, color: c.fgMuted)),
                    if (card.commentCount > 0) Text('💬 ${card.commentCount}', style: TextStyle(fontSize: 11, color: c.fgMuted)),
                    if (card.pinned) Icon(Icons.push_pin, size: 12, color: c.fgMuted),
                  ]),
                  if (card.labels.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Wrap(spacing: 4, runSpacing: 2, children: <Widget>[
                        for (final l in card.labels) Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1), decoration: BoxDecoration(color: hexColor(l['color'] as String?, c.fgMuted).withValues(alpha: 0.2), borderRadius: BorderRadius.circular(8)), child: Text('${l['name'] ?? ''}', style: TextStyle(fontSize: 10, color: c.fg))),
                      ]),
                    ),
                ]),
              ),
              if (canEdit)
                PopupMenuButton<String>(
                  key: Key('card-move-${card.id}'),
                  tooltip: tr('mytasks.board.move'),
                  icon: Icon(Icons.more_vert, size: 18, color: c.fgMuted),
                  onSelected: onMoveTo,
                  itemBuilder: (context) => <PopupMenuEntry<String>>[for (final col in columns) if (col.id != card.columnId) PopupMenuItem<String>(key: Key('move-to-${col.id}'), value: col.id, child: Text('${tr('mytasks.board.move')} · ${columnLabel(col.name)}'))],
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
