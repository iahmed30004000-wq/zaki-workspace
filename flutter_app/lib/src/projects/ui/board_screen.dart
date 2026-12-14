import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../theme/glass.dart';
import '../../theme/glass_head.dart';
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
///
/// In glass (step 7c): the head is one task's — the way back, ONE pill with the board's name and its project, «إضافة عمود» in round glass — and the
/// board is the site's: each column a rounded `surface-2` lane with its colour's dot, its name and its count, each card a raised `surface-1` card
/// with D1's one soft shadow: its key, its title, its labels, who has it, its day, its comments and steps, who made it when.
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

  void _back() => context.canPop() ? context.pop() : context.go('/projects');

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(boardProvider(widget.id));
    final c = ref.zk;
    final b = state.closed ? null : state.data;
    return Scaffold(
      backgroundColor: c.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
              child: GlassPageHead(
                backKey: const Key('board-back'),
                onBack: _back,
                title: b?.name,
                sub: b?.projectName,
                identityKey: const Key('board-identity'),
                subKey: const Key('board-project'),
                actions: <Widget>[
                  if (b != null && b.canEdit) GlassButton(key: const Key('column-new'), icon: Icons.view_column_rounded, label: tr('board.addColumn'), color: c.accent, onPressed: _addColumn),
                ],
              ),
            ),
            if (b != null && state.failure != null && state.failure!.offline)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                child: ClipRRect(borderRadius: BorderRadius.circular(12), child: QuietBar(state.failure!.message)),
              ),
            Expanded(
              child: state.closed
                  ? CenterNote(state.failure?.status == 404 ? tr('board.not_found') : tr('section.view_denied'))
                  : b == null
                      ? (state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => _ctl.refresh()) : const LoadingNote())
                      : b.columns.isEmpty
                          ? CenterNote(tr('board.no_columns'))
                          : _columns(b, c),
            ),
          ],
        ),
      ),
    );
  }

  Widget _columns(BoardAnswer b, ZkColors c) {
    final width = (MediaQuery.of(context).size.width * 0.78).clamp(240.0, 340.0);
    return ListView.builder(
      key: const Key('board-columns'),
      controller: _sideways,
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.fromLTRB(8, 4, 8, MediaQuery.paddingOf(context).bottom + 12),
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
          decoration: BoxDecoration(
            color: c.surface2,
            borderRadius: BorderRadius.circular(BoardLook.lane),
            // a card held over the lane: the accent ring of the site
            border: Border.all(color: candidates.isNotEmpty ? c.accent.withValues(alpha: 0.6) : c.surface2, width: 2),
          ),
          child: Column(children: <Widget>[
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 4, 4),
              child: Row(children: <Widget>[
                Container(width: 10, height: 10, decoration: BoxDecoration(color: tone, shape: BoxShape.circle)),
                const SizedBox(width: 8),
                // the name takes all the room up to the «+», on two lines when it needs them; the count follows it (the site's accent count)
                Expanded(
                  child: Row(children: <Widget>[
                    Flexible(child: Text(columnLabel(column.name), key: Key('column-name-${column.id}'), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, height: 1.25, fontWeight: FontWeight.w700, color: c.fg))),
                    const SizedBox(width: 8),
                    CountBadge(key: Key('column-count-${column.id}'), count: cards.length),
                  ]),
                ),
                // the site's «+» is quiet (`text-muted`): the accent is the count's, the button's and the selection's (D1)
                if (canEdit) IconButton(key: Key('card-new-${column.id}'), tooltip: tr('task.new'), icon: Icon(Icons.add_rounded, size: 22, color: c.fgMuted), onPressed: onAdd),
              ]),
            ),
            Expanded(
              child: cards.isEmpty
                  ? Center(child: Text(tr('board.dropHere'), style: TextStyle(fontSize: 13, color: c.fgMuted)))
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(8, 2, 8, 10),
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
    final theme = ref.zkTheme;
    final c = theme.colors;
    final due = card.completed ? null : dueChipOf(card.dueDate);
    final who = card.assigneeNames.isNotEmpty ? card.assigneeNames.join(' · ') : (card.assigneeName ?? tr('list.unassigned'));
    final made = (card.createdText ?? '').isEmpty
        ? ''
        : (card.createdBy ?? '').isEmpty
            ? tr('task.created_at', <String, Object?>{'when': card.createdText})
            : tr('task.created_line', <String, Object?>{'name': card.createdBy, 'when': card.createdText});
    final quiet = TextStyle(fontSize: 12, height: 1.3, color: c.fgMuted);
    // a fact longer than the card (a late day's date, many people, large letters) ends in «…» instead of running out of the card
    Widget fact(IconData icon, String text, {Color? color, Key? key}) => Row(key: key, mainAxisSize: MainAxisSize.min, children: <Widget>[
          Icon(icon, size: 14, color: color ?? c.fgMuted),
          const SizedBox(width: 3),
          Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: quiet.copyWith(color: color))),
        ]);
    final radius = BorderRadius.circular(BoardLook.card);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DecoratedBox(
        // D1's one soft shadow level: the card is raised over its lane, as the site's
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: <BoxShadow>[for (final s in theme.cardShadow) BoxShadow(color: s.color, offset: Offset(s.dx, s.dy), blurRadius: s.blur, spreadRadius: s.spread)],
        ),
        child: Material(
          color: c.surface1,
          borderRadius: radius,
          child: InkWell(
            key: Key('card-${card.id}'),
            borderRadius: radius,
            onTap: onOpen,
            child: Padding(
              // the move menu's row is a finger tall: the card starts a little higher when it has one
              padding: EdgeInsetsDirectional.fromSTEB(12, canEdit ? 0 : 8, 0, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                Row(children: <Widget>[
                  if (card.key.isNotEmpty) Text(card.key, key: Key('card-key-${card.id}'), textDirection: TextDirection.ltr, style: quiet),
                  const Spacer(),
                  if (card.pinned) Padding(padding: const EdgeInsetsDirectional.only(end: 6), child: Icon(Icons.push_pin_rounded, size: 14, color: c.fgMuted)),
                  Tooltip(
                    message: priorityText(card.priority),
                    child: Container(key: Key('card-priority-${card.id}'), width: 10, height: 10, decoration: BoxDecoration(shape: BoxShape.circle, color: priorityColor(c, card.priority))),
                  ),
                  if (canEdit)
                    // the way to move a card without dragging: a finger's size (Android's 48), however small its dots are drawn
                    SizedBox(
                      width: BoardLook.menu,
                      height: BoardLook.menu,
                      child: PopupMenuButton<String>(
                        key: Key('card-move-${card.id}'),
                        tooltip: tr('mytasks.board.move'),
                        padding: EdgeInsets.zero,
                        icon: Icon(Icons.more_horiz_rounded, size: 20, color: c.fgMuted),
                        onSelected: onMoveTo,
                        itemBuilder: (context) => <PopupMenuEntry<String>>[
                          for (final col in columns)
                            if (col.id != card.columnId) PopupMenuItem<String>(key: Key('move-to-${col.id}'), value: col.id, child: Text('${tr('mytasks.board.move')} · ${columnLabel(col.name)}')),
                        ],
                      ),
                    )
                  else
                    const SizedBox(width: 12),
                ]),
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: 2, end: 12),
                  child: Text(
                    card.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14.5, height: 1.35, fontWeight: FontWeight.w600, color: card.completed ? c.fgMuted : c.fg, decoration: card.completed ? TextDecoration.lineThrough : null),
                  ),
                ),
                if (card.labels.isNotEmpty)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: 6, end: 12),
                    // three at most, as the site's card (`labels.slice(0, 3)`)
                    child: Wrap(spacing: 4, runSpacing: 4, children: <Widget>[
                      for (final l in card.labels.take(BoardLook.labels))
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                          decoration: BoxDecoration(color: hexColor(l['color'] as String?, c.fgMuted).withValues(alpha: 0.2), borderRadius: BorderRadius.circular(999)),
                          child: Text('${l['name'] ?? ''}', style: TextStyle(fontSize: 11, color: c.fg)),
                        ),
                    ]),
                  ),
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: 8, end: 12),
                  child: Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: <Widget>[
                    fact(Icons.person_rounded, who),
                    if (due != null) fact(Icons.event_rounded, due.label, color: due.late ? c.danger : due.today ? c.warn : null, key: Key('card-due-${card.id}')),
                    if (card.commentCount > 0) fact(Icons.mode_comment_rounded, '${card.commentCount}', key: Key('card-comments-${card.id}')),
                    if (card.stepsTotal > 0) fact(Icons.checklist_rounded, '${card.stepsDone}/${card.stepsTotal}', key: Key('card-steps-${card.id}')),
                  ]),
                ),
                if (made.isNotEmpty)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: 4, end: 12),
                    child: Text(made, key: Key('card-created-${card.id}'), maxLines: 1, overflow: TextOverflow.ellipsis, style: quiet.copyWith(fontSize: 11.5)),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The measures of one board (step 7c): the corner of a lane (the site's `rounded-2xl`) and of a card (its `rounded-[10px]`, a little rounder).
abstract final class BoardLook {
  static const double lane = 18;
  static const double card = 12;

  /// The «⋯» that moves a card without dragging: Android's 48, the size of a finger.
  static const double menu = 48;

  /// A card shows three labels at most, as the site's.
  static const int labels = 3;
}
