import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../theme/palettes.g.dart';
import '../../theme/zk_theme.dart';
import '../../time/ui/time_screen.dart' show TaskTimeBox;
import '../work_models.dart';
import '../work_state.dart';
import '../work_text.dart';
import 'task_sheets.dart';
import 'work_widgets.dart';

/// ONE TASK (F2): its sheet as the site's page shows it, and every change through the task's own routes — the status (a column), done, the priority, the day,
/// «لمين» (a higher rank is a REQUEST: the site decides), the steps, the comments, the answer to a request, «ذكّرني». After each change the sheet is read again.
class TaskScreen extends ConsumerStatefulWidget {
  const TaskScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<TaskScreen> createState() => _TaskScreenState();
}

class _TaskScreenState extends ConsumerState<TaskScreen> {
  final TextEditingController _comment = TextEditingController();
  final TextEditingController _step = TextEditingController();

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
    final p = await pickOne<String>(context, title: tr('task.priority'), options: <({String value, String label, bool selected, Color? color})>[
      for (final v in const <String>['URGENT', 'HIGH', 'NORMAL', 'LOW']) (value: v, label: priorityText(v), selected: s.priority == v, color: priorityColor(c, v)),
    ]);
    if (p != null && p != s.priority) await _run(_ctl.priority(p));
  }

  Future<void> _status(TaskSheet s) async {
    final to = await pickOne<String>(context, title: tr('appshell.work.status'), options: <({String value, String label, bool selected, Color? color})>[
      for (final col in s.columns) (value: col.id, label: col.name, selected: col.id == s.columnId, color: null),
    ]);
    if (to != null && to != s.columnId) await _run(_ctl.move(to));
  }

  Future<void> _due(TaskSheet s) async {
    final now = DateTime.now();
    final current = DateTime.tryParse(s.dueDate ?? '')?.toLocal();
    final day = await showDatePicker(context: context, initialDate: current ?? now, firstDate: DateTime(now.year - 1), lastDate: DateTime(now.year + 5), helpText: tr('task.due'), cancelText: tr('task.cancel'));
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

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(taskProvider(widget.id));
    final s = state.sheet;
    final c = ref.zk;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(key: const Key('task-back'), tooltip: tr('chatc.back'), icon: const Icon(Icons.arrow_back_rounded), onPressed: () => context.canPop() ? context.pop() : context.go('/today')),
        title: Text(s?.key ?? ''),
        actions: <Widget>[
          if (s != null && s.remind) IconButton(key: const Key('task-remind'), tooltip: tr('reminder.add'), icon: const Icon(Icons.alarm_add), onPressed: () => _remind(s)),
        ],
      ),
      body: state.gone
          ? CenterNote(state.failure?.status == 403 ? tr('section.view_denied') : tr('mytasks.panel.not_found'))
          : s == null
              ? (state.failure != null ? FailedNote(title: tr('mytasks.panel.error'), failure: state.failure!, onRetry: () => _ctl.refresh()) : LoadingNote(text: tr('mytasks.panel.loading')))
              : Column(children: <Widget>[
                  if (state.failure != null && state.failure!.offline) QuietBar(state.failure!.message),
                  if (state.busy) const LinearProgressIndicator(minHeight: 2),
                  Expanded(child: RefreshIndicator(onRefresh: () => _ctl.refresh(), child: _body(s, c))),
                ]),
    );
  }

  Widget _body(TaskSheet s, ZkColors c) {
    final can = s.canEdit;
    final due = dueChipOf(s.dueDate);
    final holders = s.assigneeNames;
    return ListView(key: const Key('task-body'), physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 24), children: <Widget>[
      InkWell(
        key: const Key('task-title'),
        onTap: can ? () => _title(s) : null,
        child: Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 8), child: Text(s.title, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: c.fg, decoration: s.done ? TextDecoration.lineThrough : null))),
      ),
      if (!can) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: Text(tr('task.readOnly'), key: const Key('task-readonly'), style: TextStyle(fontSize: 12, color: c.fgMuted))),
      for (final r in s.requests) _RequestBanner(request: r, onAccept: () => _run(_ctl.accept(r.id), said: tr('taskreq.accepted')), onReturn: () => _giveBack(r)),
      if (can)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: s.done
              ? OutlinedButton(key: const Key('task-done'), onPressed: () => _run(_ctl.complete(false)), child: Text(tr('task.reopen')))
              : FilledButton(key: const Key('task-done'), onPressed: () => _run(_ctl.complete(true), said: tr('today.done_toast')), child: Text(tr('task.complete'))),
        ),
      _Field(key: const Key('task-status'), label: tr('appshell.work.status'), value: s.status, onTap: can && s.columns.isNotEmpty ? () => _status(s) : null),
      _Field(key: const Key('task-priority'), label: tr('task.priority'), value: priorityText(s.priority), valueColor: priorityColor(c, s.priority), onTap: can ? () => _priority(s) : null),
      _Field(key: const Key('task-due'), label: tr('task.due'), value: due?.label ?? tr('today.quick.no_date'), valueColor: due?.late == true ? c.danger : null, onTap: can ? () => _due(s) : null, onClear: can && s.dueDate != null ? () => _run(_ctl.due(null)) : null),
      _Field(key: const Key('task-people'), label: tr('mytasks.panel.people'), value: holders.isEmpty ? tr('mytasks.panel.nobody') : holders.join(' · '), onTap: can && s.members.isNotEmpty ? () => _people(s) : null),
      if (s.creatorName.isNotEmpty) _Field(label: tr('mytasks.panel.creator'), value: s.creatorName),
      if (s.private) _Field(label: tr('mytasks.panel.private'), value: ''),
      TaskTimeBox(key: ValueKey<String>('time-${s.id}'), taskId: s.id),
      SectionHeading(tr('task.description')),
      InkWell(
        key: const Key('task-description'),
        onTap: can ? () => _description(s) : null,
        child: Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: Align(alignment: AlignmentDirectional.centerStart, child: Text((s.description ?? '').trim().isEmpty ? tr('mytasks.panel.no_description') : s.description!, style: TextStyle(fontSize: 14, color: (s.description ?? '').trim().isEmpty ? c.fgMuted : c.fg)))),
      ),
      if (s.hasSteps) _Steps(sheet: s, onTick: (id, on) => _run(_ctl.tickStep(id, on)), onDelete: (id) => _run(_ctl.deleteStep(id)), onAdd: _addStep, controller: _step),
      SectionHeading(tr('task.commentsCount', <String, Object?>{'n': s.comments.length})),
      if (s.comments.isEmpty) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: Text(tr('tkAct.noComments'), style: TextStyle(fontSize: 13, color: c.fgMuted))),
      for (final cm in s.comments) _CommentTile(comment: cm, mine: cm.authorId == s.viewerId, onDelete: () => _deleteComment(cm)),
      if (can) _CommentBox(controller: _comment, onSend: _sendComment),
    ]);
  }

  Future<void> _addStep() async {
    final text = _step.text.trim();
    if (text.isEmpty) return;
    if (await _run(_ctl.addStep(text))) _step.clear();
  }

  Future<void> _sendComment() async {
    final text = _comment.text.trim();
    if (text.isEmpty) return;
    if (await _run(_ctl.comment(text))) _comment.clear();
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

/// One line of the task's facts: the label, its value, and a tap that changes it when the person may.
class _Field extends ConsumerWidget {
  const _Field({super.key, required this.label, required this.value, this.valueColor, this.onTap, this.onClear});
  final String label;
  final String value;
  final Color? valueColor;
  final VoidCallback? onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return InkWell(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.border, width: 0.5))),
        padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 8, 12),
        child: Row(children: <Widget>[
          SizedBox(width: 96, child: Text(label, style: TextStyle(fontSize: 13, color: c.fgMuted))),
          Expanded(child: Text(value, style: TextStyle(fontSize: 14, color: valueColor ?? c.fg))),
          if (onClear != null) IconButton(key: const Key('task-due-clear'), tooltip: tr('today.quick.no_date'), icon: Icon(Icons.close, size: 18, color: c.fgMuted), onPressed: onClear),
          if (onTap != null && onClear == null) Icon(Icons.chevron_left, size: 18, color: c.fgMuted),
        ]),
      ),
    );
  }
}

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
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: c.warn.withValues(alpha: 0.1), border: Border.all(color: c.warn.withValues(alpha: 0.4), width: 0.5), borderRadius: BorderRadius.circular(10)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        Text(text, style: TextStyle(fontSize: 14, color: c.fg)),
        if (!waiting)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(children: <Widget>[
              FilledButton(key: const Key('request-accept'), onPressed: onAccept, child: Text(tr('taskreq.accept'))),
              const SizedBox(width: 8),
              OutlinedButton(key: const Key('request-return'), onPressed: onReturn, child: Text(tr('taskreq.return'))),
            ]),
          ),
      ]),
    );
  }
}

class _Steps extends ConsumerWidget {
  const _Steps({required this.sheet, required this.onTick, required this.onDelete, required this.onAdd, required this.controller});
  final TaskSheet sheet;
  final void Function(String id, bool done) onTick;
  final void Function(String id) onDelete;
  final VoidCallback onAdd;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final steps = sheet.steps;
    final done = steps.where((x) => x.done).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
      SectionHeading(tr('steps.title')),
      if (steps.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 4), child: Text(tr('steps.progress', <String, Object?>{'done': done, 'total': steps.length}), style: TextStyle(fontSize: 12, color: c.fgMuted))),
      for (final st in steps)
        Container(
          key: Key('step-${st.id}'),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.border, width: 0.5))),
          child: Row(children: <Widget>[
            Checkbox(key: Key('step-tick-${st.id}'), value: st.done, onChanged: sheet.canEditSteps ? (on) => onTick(st.id, on ?? false) : null),
            Expanded(child: Text(st.title, style: TextStyle(fontSize: 14, color: st.done ? c.fgMuted : c.fg, decoration: st.done ? TextDecoration.lineThrough : null))),
            if (sheet.canEditSteps) IconButton(key: Key('step-delete-${st.id}'), tooltip: tr('steps.remove'), icon: Icon(Icons.close, size: 18, color: c.fgMuted), onPressed: () => onDelete(st.id)),
          ]),
        ),
      if (steps.isEmpty && !sheet.canEditSteps) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: Text(tr('steps.empty'), style: TextStyle(fontSize: 13, color: c.fgMuted))),
      if (sheet.canEditSteps)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: TextField(
            key: const Key('step-field'),
            controller: controller,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => onAdd(),
            decoration: InputDecoration(hintText: tr('steps.add_placeholder'), suffixIcon: IconButton(key: const Key('step-add'), tooltip: tr('steps.add'), icon: const Icon(Icons.add), onPressed: onAdd)),
          ),
        ),
    ]);
  }
}

class _CommentTile extends ConsumerWidget {
  const _CommentTile({required this.comment, required this.mine, required this.onDelete});
  final SheetComment comment;
  final bool mine;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final when = DateTime.tryParse(comment.createdAt);
    return Container(
      key: Key('comment-${comment.id}'),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.border, width: 0.5))),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 8, 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Text(<String>[comment.author, if (when != null) dueChipOf(comment.createdAt)?.label ?? ''].where((x) => x.isNotEmpty).join(' · '), style: TextStyle(fontSize: 12, color: c.fgMuted)),
            const SizedBox(height: 2),
            Text(comment.body, style: TextStyle(fontSize: 14, color: c.fg)),
          ]),
        ),
        if (mine) IconButton(key: Key('comment-delete-${comment.id}'), tooltip: tr('comment.delete'), icon: Icon(Icons.delete_outline, size: 18, color: c.fgMuted), onPressed: onDelete),
      ]),
    );
  }
}

class _CommentBox extends StatelessWidget {
  const _CommentBox({required this.controller, required this.onSend});
  final TextEditingController controller;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: TextField(
          key: const Key('comment-field'),
          controller: controller,
          minLines: 1,
          maxLines: 5,
          decoration: InputDecoration(hintText: tr('comment.placeholder'), suffixIcon: IconButton(key: const Key('comment-send'), tooltip: tr('comment.submit'), icon: const Icon(Icons.send), onPressed: onSend)),
        ),
      );
}
