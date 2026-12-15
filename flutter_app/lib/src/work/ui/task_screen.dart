import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../chat/ui/avatar.dart';
import '../../i18n/dates.dart';
import '../../i18n/i18n.dart';
import '../../theme/glass.dart';
import '../../theme/glass_head.dart';
import '../../theme/glass_page.dart';
import '../../theme/palettes.g.dart';
import '../../theme/size_reporter.dart';
import '../../theme/zk_theme.dart';
import '../../time/ui/time_screen.dart' show TaskTimeBox;
import '../work_models.dart';
import '../work_state.dart';
import '../work_text.dart';
import 'task_sheets.dart';
import 'work_widgets.dart';

/// The measures of one task's page (docs/flutter/REVIEW.md, step 7b).
abstract final class TaskLook {
  /// The height of «إكمال» / «إعادة فتح»: the Kotlin app's round done button.
  static const double done = 46;

  /// The round send button of the comment box, as the conversation's.
  static const double send = 46;
}

/// ONE TASK (F2): its sheet as the site's page shows it, and every change through the task's own routes — the status (a column), done, the priority, the day,
/// «لمين» (a higher rank is a REQUEST: the site decides), the steps, the comments, the answer to a request, «ذكّرني». After each change the sheet is read again.
///
/// In glass (step 7b): the head floats over the page as the conversation's does — the way back, ONE pill with the task's key and its board, «ذكّرني» —
/// and the comment box is a glass composer at the bottom, above the keyboard. Between them the page is the site's, in the Kotlin app's order: the
/// title with who made it and when, the status, the priority and the day as solid capsules, the round done button, the fields as a list with their
/// icons, the description, the steps with their progress, the comments as bubbles beside their author's picture.
class TaskScreen extends ConsumerStatefulWidget {
  const TaskScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<TaskScreen> createState() => _TaskScreenState();
}

class _TaskScreenState extends ConsumerState<TaskScreen> {
  final TextEditingController _comment = TextEditingController();
  final TextEditingController _step = TextEditingController();

  /// The comments' heading: a sent comment is brought into sight under it.
  final GlobalKey _commentsKey = GlobalKey();

  /// The room the comment box takes, measured: the page ends above it.
  double _bottom = 0;

  @override
  void dispose() {
    _comment.dispose();
    _step.dispose();
    super.dispose();
  }

  TaskController get _ctl => ref.read(taskProvider(widget.id).notifier);

  /// Runs a change and says calmly what came of it: the site's own sentence when it refused, the request note when it was only asked.
  Future<bool> _run(Future<TaskOutcome> change, {String? said}) async {
    final outcome = await change;
    if (!mounted) return false;
    final failure = outcome.failure;
    if (failure != null) {
      toastFailure(context, failure);
      return false;
    }
    if (outcome.asked) {
      toast(context, tr('taskreq.created'));
    } else if (said != null) {
      toast(context, said);
    }
    return true;
  }

  Future<void> _title(TaskSheet s) async {
    final text = await askText(context, title: tr('task.title'), initial: s.title);
    if (text == null || text.trim().isEmpty || text.trim() == s.title) return;
    await _run(_ctl.rename(text), said: tr('task.updated'));
  }

  Future<void> _description(TaskSheet s) async {
    final text = await askText(context, title: tr('task.description'), initial: s.description ?? '', hint: tr('task.descriptionPlaceholder'), multiline: true);
    if (text == null || text == (s.description ?? '')) return;
    await _run(_ctl.describe(text), said: tr('task.updated'));
  }

  Future<void> _priority(TaskSheet s) async {
    final c = ref.zk;
    final p = await pickOne<String>(
      context,
      title: tr('task.priority'),
      options: <({String value, String label, bool selected, Color? color})>[
        for (final v in const <String>['URGENT', 'HIGH', 'NORMAL', 'LOW']) (value: v, label: priorityText(v), selected: s.priority == v, color: priorityColor(c, v)),
      ],
    );
    if (p != null && p != s.priority) await _run(_ctl.priority(p));
  }

  /// «مين بيشوفها؟». Going to the whole space is said plainly first (⚠️ with its 🔧), then confirmed; the site's own refusal is shown as it is.
  Future<void> _visibility(TaskSheet s) async {
    final c = ref.zk;
    final v = await pickOne<String>(
      context,
      title: tr('taskpriv.label'),
      options: <({String value, String label, bool selected, Color? color})>[
        (value: 'SPACE', label: tr('taskpriv.space'), selected: !s.private, color: null),
        (value: 'PARTICIPANTS', label: tr('taskpriv.participants'), selected: s.private, color: c.fgMuted),
      ],
    );
    if (v == null || !mounted || (v != 'SPACE') == s.private) return;
    if (v == 'SPACE') {
      final sure = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text('${tr('taskpriv.warn_public')}\n${tr('taskpriv.fix_public')}', key: const Key('visibility-warning')),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(tr('task.cancel'))),
            FilledButton(key: const Key('visibility-public-yes'), onPressed: () => Navigator.of(context).pop(true), child: Text(tr('taskpriv.make_public'))),
          ],
        ),
      );
      if (sure != true || !mounted) return;
    }
    await _run(_ctl.visibility(v), said: tr('task.updated'));
  }

  Future<void> _pin(TaskSheet s) => _run(_ctl.pin(!s.pinned), said: s.pinned ? tr('pin.undone') : tr('pin.done')).then((_) {});

  Future<void> _status(TaskSheet s) async {
    final to = await pickOne<String>(
      context,
      title: tr('appshell.work.status'),
      options: <({String value, String label, bool selected, Color? color})>[for (final col in s.columns) (value: col.id, label: col.name, selected: col.id == s.columnId, color: null)],
    );
    if (to != null && to != s.columnId) await _run(_ctl.move(to));
  }

  Future<void> _due(TaskSheet s) async {
    final now = DateTime.now();
    final current = DateTime.tryParse(s.dueDate ?? '')?.toLocal();
    final day = await showDatePicker(
      context: context,
      initialDate: current ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
      helpText: tr('task.due'),
      cancelText: tr('task.cancel'),
      builder: keepPickerSize,
    );
    if (day != null) await _run(_ctl.due(day));
  }

  Future<void> _people(TaskSheet s) async {
    final ids = await pickPeople(context, people: s.members, selected: s.assigneeIds);
    if (ids == null) return;
    await _run(_ctl.assign(ids));
  }

  Future<void> _remind(TaskSheet s) async {
    final at = await pickReminder(context);
    if (at == null) return;
    await _run(_ctl.remind(s.title, at), said: tr('reminder.saved'));
  }

  Future<void> _giveBack(AssignRequest r) async {
    final reason = await askText(context, title: tr('taskreq.return'), hint: tr('taskreq.reason'), multiline: true, confirm: tr('taskreq.return.send'));
    if (reason == null || !mounted) return;
    if (reason.trim().isEmpty) {
      toast(context, tr('taskreq.reason_required'));
      return;
    }
    await _run(_ctl.giveBack(r.id, reason), said: tr('taskreq.returned'));
  }

  void _back() => context.canPop() ? context.pop() : context.go('/today');

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(taskProvider(widget.id));
    final s = state.sheet;
    final c = ref.zk;
    final shown = s != null && !state.gone;
    final composer = shown && s.canEdit;
    final offline = state.failure != null && state.failure!.offline && s != null;
    // the head in glass, over the page (`GlassHeadedPage`)
    final head = Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _TaskHead(sheet: s, onBack: _back, onRemind: shown && s.remind ? () => _remind(s) : null),
          if (offline)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: ClipRRect(borderRadius: BorderRadius.circular(12), child: QuietBar(state.failure!.message)),
            ),
        ],
      ),
    );
    return Scaffold(
      backgroundColor: c.surface,
      // the page starts under the phone's clock, as «مهامي» does: nothing runs behind the clock, only behind the glass
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              // one page from the first frame: the head is measured while the task is on its way, so the task lands below it, never under it
              child: GlassHeadedPage(
                scrollKey: const Key('task-body'),
                head: head,
                busy: shown && state.busy,
                onRefresh: () => _ctl.refresh(),
                slivers: shown
                    ? _page(s, c, bottom: composer ? _bottom + 16 : 24)
                    : <Widget>[
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: state.gone
                              ? CenterNote(state.failure?.status == 403 ? tr('section.view_denied') : tr('mytasks.panel.not_found'))
                              : state.failure != null
                              ? FailedNote(title: tr('mytasks.panel.error'), failure: state.failure!, onRetry: () => _ctl.refresh())
                              : LoadingNote(text: tr('mytasks.panel.loading')),
                        ),
                      ],
              ),
            ),
            // the comment box: a glass composer at the bottom, above the keyboard (the Scaffold lifts the page with it)
            if (composer)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: SizeReporter(
                  onSize: (size) {
                    if ((size.height - _bottom).abs() > 0.5 && mounted) setState(() => _bottom = size.height);
                  },
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                      child: _CommentComposer(controller: _comment, onSend: _sendComment),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// The page under its head (`GlassHeadedPage` keeps the head's room pinned at its top). The page is built whole; only the comments are built as
  /// they come into sight.
  List<Widget> _page(TaskSheet s, ZkColors c, {required double bottom}) {
    final can = s.canEdit;
    final due = dueChipOf(s.dueDate);
    final late = due?.late == true && !s.done;
    // a done task is late for nothing: its past day is a plain day, as the site's page writes it («11 كانون الأول», never «متأخرة · …»)
    final day = due == null ? null : (s.done && due.late ? fmtShort(DateTime.parse(s.dueDate!).toLocal()) : due.label);
    final holders = s.assigneeNames;
    final created = fmtStamp(s.createdAt);
    final comments = s.comments;
    return <Widget>[
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // the head of the page: the title (✎ when it may be renamed), who made it and when, then the status, the priority and the day as capsules
              InkWell(
                key: const Key('task-title'),
                onTap: can ? () => _title(s) : null,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 12, 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          s.title,
                          style: TextStyle(fontSize: 22, height: 1.3, fontWeight: FontWeight.w700, color: s.done ? c.fgMuted : c.fg, decoration: s.done ? TextDecoration.lineThrough : null),
                        ),
                      ),
                      if (can)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(start: 8, top: 6),
                          child: Icon(Icons.edit_rounded, size: 18, color: c.fgMuted),
                        ),
                    ],
                  ),
                ),
              ),
              // «أنشأها سارة · 25 تشرين الثاني 14:30», as the site's page says it under the title
              if (s.creatorName.isNotEmpty || created.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
                  child: Text(
                    s.creatorName.isEmpty
                        ? tr('task.created_at', <String, Object?>{'when': created})
                        : created.isEmpty
                        ? '${tr('mytasks.panel.creator')} ${s.creatorName}'
                        : tr('task.created_line', <String, Object?>{'name': s.creatorName, 'when': created}),
                    key: const Key('task-created'),
                    style: TextStyle(fontSize: 13, color: c.fgMuted),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    StateCapsule(key: const Key('task-pill-status'), text: s.status, color: s.done ? c.ok : c.info),
                    StateCapsule(key: const Key('task-pill-priority'), text: priorityText(s.priority), color: priorityColor(c, s.priority)),
                    if (day != null) StateCapsule(key: const Key('task-pill-due'), text: day, color: late ? c.danger : c.fgMuted),
                    if (s.private) StateCapsule(key: const Key('task-pill-private'), text: tr('mytasks.panel.private'), color: c.fgMuted),
                    if (s.pinned) StateCapsule(key: const Key('task-pill-pinned'), text: tr('pin.pinned'), color: c.accent),
                  ],
                ),
              ),
              if (!can)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(10)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        child: Text(
                          tr('task.readOnly'),
                          key: const Key('task-readonly'),
                          style: TextStyle(fontSize: 13, color: c.warn),
                        ),
                      ),
                    ),
                  ),
                ),
              for (final r in s.requests)
                _RequestBanner(
                  request: r,
                  onAccept: () => _run(_ctl.accept(r.id), said: tr('taskreq.accepted')),
                  onReturn: () => _giveBack(r),
                ),
              if (can)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                  child: _DoneButton(
                    done: s.done,
                    onPressed: () => s.done ? _run(_ctl.complete(false)) : _run(_ctl.complete(true), said: tr('today.done_toast')),
                  ),
                ),
              const SizedBox(height: 8),
              _Field(
                key: const Key('task-status'),
                icon: Icons.view_column_rounded,
                label: tr('appshell.work.status'),
                value: s.status,
                onTap: can && s.columns.isNotEmpty ? () => _status(s) : null,
                first: true,
              ),
              _Field(
                key: const Key('task-priority'),
                icon: Icons.flag_rounded,
                label: tr('task.priority'),
                value: priorityText(s.priority),
                valueColor: priorityColor(c, s.priority),
                onTap: can ? () => _priority(s) : null,
              ),
              _Field(
                key: const Key('task-due'),
                icon: Icons.event_rounded,
                label: tr('task.due'),
                value: day ?? tr('today.quick.no_date'),
                valueColor: late ? c.danger : null,
                onTap: can ? () => _due(s) : null,
                onClear: can && s.dueDate != null ? () => _run(_ctl.due(null)) : null,
              ),
              _Field(
                key: const Key('task-people'),
                icon: Icons.person_rounded,
                label: tr('mytasks.panel.people'),
                value: holders.isEmpty ? tr('mytasks.panel.nobody') : holders.join(' · '),
                people: holders,
                onTap: can && s.members.isNotEmpty ? () => _people(s) : null,
              ),
              _Field(
                key: const Key('task-visibility'),
                icon: s.private ? Icons.lock_rounded : Icons.groups_rounded,
                label: tr('taskpriv.label'),
                value: s.private ? tr('taskpriv.participants') : tr('taskpriv.space'),
                onTap: can ? () => _visibility(s) : null,
              ),
              if (s.private)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                  child: Text(tr('taskpriv.hint_private'), key: const Key('task-visibility-hint'), style: TextStyle(fontSize: 13, color: c.fgMuted)),
                ),
              if (can)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    key: const Key('task-pin'),
                    onPressed: () => _pin(s),
                    icon: Icon(s.pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined, size: 18),
                    label: Text(s.pinned ? tr('pin.unpin') : tr('pin.button')),
                  ),
                ),
              TaskTimeBox(key: ValueKey<String>('time-${s.id}'), taskId: s.id),
              _Heading(icon: Icons.notes_rounded, text: tr('task.description')),
              InkWell(
                key: const Key('task-description'),
                onTap: can ? () => _description(s) : null,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      (s.description ?? '').trim().isEmpty ? tr('mytasks.panel.no_description') : s.description!,
                      style: TextStyle(fontSize: 15, height: 1.5, color: (s.description ?? '').trim().isEmpty ? c.fgMuted : c.fg),
                    ),
                  ),
                ),
              ),
              if (s.hasSteps)
                _Steps(
                  sheet: s,
                  onTick: (id, on) => _run(_ctl.tickStep(id, on)),
                  onDelete: (id) => _run(_ctl.deleteStep(id)),
                  onAdd: _addStep,
                  controller: _step,
                  clear: EdgeInsets.fromLTRB(20, 20, 20, bottom + 20),
                ),
              _Heading(key: _commentsKey, icon: Icons.mode_comment_rounded, text: tr('tkAct.comments'), count: comments.length),
              if (comments.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text(tr('tkAct.noComments'), style: TextStyle(fontSize: 14, color: c.fgMuted)),
                ),
            ],
          ),
        ),
        // newest first, as the site shows them: each one a bubble of «the others» beside its author's picture
        SliverList.builder(
          itemCount: comments.length,
          itemBuilder: (context, i) => _CommentBubble(comment: comments[i], mine: comments[i].authorId == s.viewerId, onDelete: () => _deleteComment(comments[i])),
        ),
        SliverToBoxAdapter(child: SizedBox(height: bottom)),
      ];
  }

  Future<void> _addStep() async {
    final text = _step.text.trim();
    if (text.isEmpty) return;
    if (await _run(_ctl.addStep(text))) _step.clear();
  }

  Future<void> _sendComment() async {
    final text = _comment.text.trim();
    if (text.isEmpty) return;
    if (!await _run(_ctl.comment(text)) || !mounted) return;
    _comment.clear();
    // the comment just written is the first under the heading: bring it into sight, above the box it was written in — once the page has drawn it
    // (before that frame the page is as long as it was, and the reveal would stop short of the new comment)
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final heading = _commentsKey.currentContext;
    if (heading == null || !heading.mounted) return;
    final still = MediaQuery.disableAnimationsOf(heading);
    await Scrollable.ensureVisible(heading, alignment: 0.2, duration: still ? Duration.zero : const Duration(milliseconds: 200));
  }

  Future<void> _deleteComment(SheetComment cm) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(tr('comment.deleteConfirm')),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(tr('task.cancel'))),
          FilledButton(key: const Key('comment-delete-yes'), onPressed: () => Navigator.of(context).pop(true), child: Text(tr('comment.delete'))),
        ],
      ),
    );
    if (sure == true) await _run(_ctl.deleteComment(cm.id));
  }
}

/// The head of the page in glass, as the conversation's (`ConversationGlassHeader`): the way back («→», at the right), ONE pill with the task's
/// key and the board it is on (the site's «في لوحة …»), and «ذكّرني» when the site offers it.
class _TaskHead extends ConsumerWidget {
  const _TaskHead({required this.sheet, required this.onBack, this.onRemind});
  final TaskSheet? sheet;
  final VoidCallback onBack;
  final VoidCallback? onRemind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final s = sheet;
    return GlassPageHead(
      backKey: const Key('task-back'),
      onBack: onBack,
      title: s?.key,
      sub: s == null || s.boardName.isEmpty ? null : tr('task.inBoard', <String, Object?>{'name': s.boardName}),
      identityKey: const Key('task-identity'),
      subKey: const Key('task-board'),
      actions: <Widget>[
        if (onRemind != null) GlassButton(key: const Key('task-remind'), icon: Icons.alarm_add_rounded, label: tr('reminder.add'), color: c.accent, onPressed: onRemind),
      ],
    );
  }
}

/// «إكمال» / «إعادة فتح»: the Kotlin app's round done button across the page — the accent with the tick while the task is open, quiet with the
/// way back once it is done.
class _DoneButton extends ConsumerWidget {
  const _DoneButton({required this.done, required this.onPressed});
  final bool done;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final fill = done ? c.surface2 : c.accent;
    final ink = done ? c.fg : c.accentFg;
    return SizedBox(
      height: TaskLook.done,
      width: double.infinity,
      child: FilledButton.icon(
        key: const Key('task-done'),
        style: FilledButton.styleFrom(backgroundColor: fill, foregroundColor: ink, shape: const StadiumBorder(), elevation: 0),
        onPressed: onPressed,
        icon: Icon(done ? Icons.replay_rounded : Icons.check_circle_rounded, size: 20, color: ink),
        // the size and weight on the words, so they keep the button's (the app's) font
        label: Text(done ? tr('task.reopen') : tr('task.complete'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
      ),
    );
  }
}

/// One line of the task's facts (the Kotlin app's `Field`): its icon, the label, its value — the people with their pictures — and a tap that changes
/// it when the person may. Full width, a thin line between (D1: lists, not cards).
class _Field extends ConsumerWidget {
  const _Field({super.key, required this.icon, required this.label, required this.value, this.valueColor, this.people = const <String>[], this.onTap, this.onClear, this.first = false});
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;
  final List<String> people;
  final VoidCallback? onTap;
  final VoidCallback? onClear;
  final bool first;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final line = BorderSide(color: c.border, width: 0.5);
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        decoration: BoxDecoration(
          border: Border(top: first ? line : BorderSide.none, bottom: line),
        ),
        padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 8, 6),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 20, color: c.fgMuted),
            const SizedBox(width: 12),
            SizedBox(
              width: 96,
              child: Text(label, style: TextStyle(fontSize: 13, color: c.fgMuted)),
            ),
            for (final p in people.take(3))
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 4),
                child: ZkAvatar(name: p, size: 24),
              ),
            if (people.isNotEmpty) const SizedBox(width: 2),
            Expanded(
              child: Text(
                value,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 15, color: valueColor ?? c.fg),
              ),
            ),
            if (onClear != null)
              IconButton(
                key: const Key('task-due-clear'),
                tooltip: tr('today.quick.no_date'),
                icon: Icon(Icons.close_rounded, size: 18, color: c.fgMuted),
                onPressed: onClear,
              ),
            // «‹»: Material's chevron_right turns with the reading direction, so a right-to-left page draws it pointing left, where the reader goes
            if (onTap != null && onClear == null) Icon(Icons.chevron_right_rounded, size: 20, color: c.fgMuted),
          ],
        ),
      ),
    );
  }
}

/// The heading of a part of the page (the Kotlin app's `SoftCard` title): its icon in the accent, the words, and how many when it counts.
class _Heading extends ConsumerWidget {
  const _Heading({super.key, required this.icon, required this.text, this.count});
  final IconData icon;
  final String text;
  final int? count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 18, 16, 8),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 18, color: c.accent),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fg),
            ),
          ),
          if (count != null && count! > 0)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 8),
              child: DecoratedBox(
                decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(999)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                  child: Text(
                    '$count',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.fgMuted),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A request to give the task to somebody of a higher rank: a solid note (never glass), the addressee or the owner answers it, the asker waits.
class _RequestBanner extends ConsumerWidget {
  const _RequestBanner({required this.request, required this.onAccept, required this.onReturn});
  final AssignRequest request;
  final VoidCallback onAccept;
  final VoidCallback onReturn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final waiting = request.mode == 'waiting';
    final byOwner = request.mode == 'owner';
    final text = waiting
        ? tr('taskreq.waiting', <String, Object?>{'to': request.toName})
        : byOwner
        ? tr('taskreq.banner.owner', <String, Object?>{'from': request.fromName, 'to': request.toName})
        : tr('taskreq.banner', <String, Object?>{'from': request.fromName});
    return Container(
      key: Key('request-${request.id}'),
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.surface2,
        border: Border.all(color: c.info.withValues(alpha: 0.5), width: 1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(text, style: TextStyle(fontSize: 14, height: 1.45, color: c.fg)),
          if (!waiting)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                children: <Widget>[
                  FilledButton(
                    key: const Key('request-accept'),
                    style: FilledButton.styleFrom(shape: const StadiumBorder()),
                    onPressed: onAccept,
                    child: Text(tr('taskreq.accept')),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    key: const Key('request-return'),
                    style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
                    onPressed: onReturn,
                    child: Text(tr('taskreq.return')),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Steps extends ConsumerWidget {
  const _Steps({required this.sheet, required this.onTick, required this.onDelete, required this.onAdd, required this.controller, required this.clear});
  final TaskSheet sheet;
  final void Function(String id, bool done) onTick;
  final void Function(String id) onDelete;
  final VoidCallback onAdd;
  final TextEditingController controller;

  /// How far the field stays from the edges when it takes the keyboard: clear of the head above and the comment box below.
  final EdgeInsets clear;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final steps = sheet.steps;
    final done = steps.where((x) => x.done).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _Heading(icon: Icons.checklist_rounded, text: tr('steps.title')),
        // the progress: a thin bar of the accent and «done of total» (the Kotlin app's)
        if (steps.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(key: const Key('steps-progress'), value: done / steps.length, minHeight: 6, color: c.accent, backgroundColor: c.surface2),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  tr('steps.progress', <String, Object?>{'done': done, 'total': steps.length}),
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.fgMuted),
                ),
              ],
            ),
          ),
        for (final st in steps)
          Container(
            key: Key('step-${st.id}'),
            constraints: const BoxConstraints(minHeight: 48),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: c.border, width: 0.5)),
            ),
            padding: const EdgeInsetsDirectional.only(start: 4),
            child: Row(
              children: <Widget>[
                Checkbox(key: Key('step-tick-${st.id}'), shape: const CircleBorder(), value: st.done, onChanged: sheet.canEditSteps ? (on) => onTick(st.id, on ?? false) : null),
                Expanded(
                  child: Text(
                    st.title,
                    style: TextStyle(fontSize: 15, color: st.done ? c.fgMuted : c.fg, decoration: st.done ? TextDecoration.lineThrough : null),
                  ),
                ),
                if (sheet.canEditSteps)
                  IconButton(
                    key: Key('step-delete-${st.id}'),
                    tooltip: tr('steps.remove'),
                    icon: Icon(Icons.close_rounded, size: 18, color: c.fgMuted),
                    onPressed: () => onDelete(st.id),
                  ),
              ],
            ),
          ),
        if (steps.isEmpty && !sheet.canEditSteps)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(tr('steps.empty'), style: TextStyle(fontSize: 14, color: c.fgMuted)),
          ),
        // a new step is one more row of the list: «+» where the ticks stand, then the words (never a second box like the comment one)
        if (sheet.canEditSteps)
          Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsetsDirectional.only(start: 4, end: 16),
            child: Row(
              children: <Widget>[
                IconButton(
                  key: const Key('step-add'),
                  tooltip: tr('steps.add'),
                  icon: Icon(Icons.add_rounded, color: c.accent),
                  onPressed: onAdd,
                ),
                Expanded(
                  child: TextField(
                    key: const Key('step-field'),
                    controller: controller,
                    scrollPadding: clear,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => onAdd(),
                    style: TextStyle(fontSize: 15, color: c.fg),
                    decoration: InputDecoration(
                      hintText: tr('steps.add_placeholder'),
                      hintStyle: TextStyle(fontSize: 15, color: c.accent),
                      isDense: true,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// One comment as the Kotlin app draws it: a bubble of «the others» beside its author's picture — the name in its colour, the words, the day — and,
/// for the person's own, the way to delete it.
class _CommentBubble extends ConsumerWidget {
  const _CommentBubble({required this.comment, required this.mine, required this.onDelete});
  final SheetComment comment;
  final bool mine;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final when = fmtStamp(comment.createdAt);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // the tail at the bottom of the side the picture is on (the start)
    final tail = const Radius.circular(4);
    const round = Radius.circular(17);
    return Padding(
      key: Key('comment-${comment.id}'),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 4, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          ZkAvatar(name: comment.author, size: 32),
          const SizedBox(width: 8),
          Flexible(
            child: DecoratedBox(
              key: Key('comment-bubble-${comment.id}'),
              decoration: BoxDecoration(
                color: c.bubbleIn,
                borderRadius: BorderRadius.only(topLeft: round, topRight: round, bottomLeft: rtl ? round : tail, bottomRight: rtl ? tail : round),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      comment.author,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: avatarColor(c, comment.author)),
                    ),
                    const SizedBox(height: 2),
                    Text(comment.body, style: TextStyle(fontSize: 15, height: 1.45, color: c.bubbleInFg)),
                    if (when.isNotEmpty)
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: Text(when, style: TextStyle(fontSize: 11, color: c.fgMuted)),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (mine)
            IconButton(
              key: Key('comment-delete-${comment.id}'),
              tooltip: tr('comment.delete'),
              icon: Icon(Icons.delete_outline_rounded, size: 20, color: c.fgMuted),
              onPressed: onDelete,
            )
          else
            const SizedBox(width: 8),
        ],
      ),
    );
  }
}

/// The comment box: the conversation's composer pill in glass with the round accent send button beside it.
class _CommentComposer extends ConsumerWidget {
  const _CommentComposer({required this.controller, required this.onSend});
  final TextEditingController controller;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        Expanded(
          child: Glass(
            key: const Key('comment-pill'),
            radius: 23,
            child: TextField(
              key: const Key('comment-field'),
              controller: controller,
              minLines: 1,
              maxLines: 5,
              keyboardType: TextInputType.multiline,
              textInputAction: TextInputAction.newline,
              style: TextStyle(fontSize: 16, color: c.fg),
              decoration: InputDecoration(
                hintText: tr('comment.placeholder'),
                hintStyle: TextStyle(fontSize: 16, color: c.fgMuted),
                isDense: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        GlassButton(key: const Key('comment-send'), icon: Icons.send_rounded, label: tr('comment.submit'), size: TaskLook.send, iconSize: 22, tone: GlassTone.accent, onPressed: onSend),
      ],
    );
  }
}
