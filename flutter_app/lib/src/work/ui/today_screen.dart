import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/session.dart';
import '../../i18n/i18n.dart';
import '../../theme/palettes.g.dart';
import '../../theme/zk_theme.dart';
import '../work_models.dart';
import '../work_state.dart';
import '../work_text.dart';
import 'work_widgets.dart';

/// «اليوم» (F2): the person's day in the space they are in — the next task, what is late, what is today, what waits for them, what they were mentioned in, their
/// reminders, and a line to add a task. It opens at once from what the phone kept and says calmly when the network is down.
class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  bool _showRest = false;

  @override
  void initState() {
    super.initState();
    // opening the tab reads the day again (a task changed on its own screen shows here at once)
    unawaited(Future<void>.microtask(() => ref.read(todayProvider.notifier).refresh()));
  }

  Future<void> _open(String taskId) async {
    await context.push('/task/$taskId');
    if (mounted) unawaited(ref.read(todayProvider.notifier).refresh());
  }

  Future<void> _tick(String taskId) async {
    tickFeedback();
    final failure = await ref.read(todayProvider.notifier).complete(taskId);
    if (!mounted) return;
    toast(context, failure == null ? tr('today.done_toast') : (hasWord(failure.key ?? '') ? failure.message : tr('today.done_failed')));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(todayProvider);
    final c = ref.zk;
    final answer = state.answer;
    final failure = state.failure;
    return Scaffold(
      appBar: AppBar(title: Text(tr('today.title'))),
      body: Column(children: <Widget>[
        if (failure != null && failure.offline && answer != null) QuietBar(failure.message),
        Expanded(
          child: !state.loaded && answer == null
              ? const LoadingNote()
              : state.closed
                  ? CenterNote(tr('section.view_denied'))
                  : answer == null
                      ? FailedNote(title: tr('mytasks.error.load'), failure: failure!, onRetry: () => ref.read(todayProvider.notifier).refresh())
                      : RefreshIndicator(onRefresh: () => ref.read(todayProvider.notifier).refresh(), child: _body(answer, state, c)),
        ),
      ]),
    );
  }

  Widget _body(TodayAnswer a, TodayState state, ZkColors c) {
    final me = ref.watch(sessionProvider).me;
    if (!a.hasSpaces) {
      return ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[SizedBox(height: 320, child: CenterNote(tr('today.empty.no_space_title'), hint: tr('today.empty.no_space_hint')))]);
    }
    final due = <TodayTask>[...a.overdue, ...a.today];
    final counts = a.counts;
    final total = counts.doneToday + counts.overdue + counts.today;
    final later = _showRest ? a.later : a.later.take(5).toList(growable: false);
    // the floating bar of the shell stands at the bottom (MediaQuery holds it): the day ends above it
    return ListView(key: const Key('today-list'), physics: const AlwaysScrollableScrollPhysics(), padding: EdgeInsets.only(bottom: 24 + MediaQuery.paddingOf(context).bottom), children: <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          Text(greetingOf(a.period, a.firstName, me?.name ?? ''), key: const Key('today-greeting'), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: c.fg)),
          if (a.dateLabel.isNotEmpty || a.spaceName != null) Text(<String>[a.dateLabel, if (a.spaceName != null) a.spaceName!].where((s) => s.isNotEmpty).join(' · '), style: TextStyle(fontSize: 13, color: c.fgMuted)),
        ]),
      ),
      if (a.mission != null) _Mission(task: a.mission!, onOpen: () => _open(a.mission!.id), onDone: () => _tick(a.mission!.id)),
      if (total > 0) _Progress(done: counts.doneToday, total: total),
      if (due.isEmpty && a.mission == null) Padding(padding: const EdgeInsets.all(24), child: Center(child: Text(tr('today.tasks.nothing_today'), key: const Key('today-nothing'), style: TextStyle(color: c.fgMuted)))),
      if (a.overdue.isNotEmpty) ...<Widget>[
        SectionHeading(tr('mytasks.due.overdue'), count: a.overdue.length, color: c.danger),
        for (final t in a.overdue) _row(t),
      ],
      if (a.today.isNotEmpty) ...<Widget>[
        SectionHeading(tr('today.tasks.title'), count: a.today.length),
        for (final t in a.today) _row(t),
      ],
      if (a.later.isNotEmpty) ...<Widget>[
        SectionHeading(tr('today.tasks.later'), count: a.later.length),
        for (final t in later) _row(t),
        if (!_showRest && a.later.length > later.length)
          TextButton(key: const Key('today-show-rest'), onPressed: () => setState(() => _showRest = true), child: Text(tr('today.tasks.show_rest', <String, Object?>{'n': a.later.length - later.length}))),
      ],
      if (a.quickAdd != null) _QuickAdd(quick: a.quickAdd!),
      if ((a.waiting?.total ?? 0) > 0) ...<Widget>[
        SectionHeading(tr('appshell.work.waiting'), count: a.waiting!.total),
        for (final r in a.waiting!.rows) _InboxTile(row: r),
      ],
      if ((a.mentions?.total ?? 0) > 0) ...<Widget>[
        SectionHeading(tr('today.mentions.title'), count: a.mentions!.total),
        for (final r in a.mentions!.rows) _InboxTile(row: r, count: r.count),
      ],
      if (a.followUps.isNotEmpty) ...<Widget>[
        SectionHeading(tr('today.follow.title'), count: a.followUps.length),
        for (final f in a.followUps) _Plain(title: f.title, trailing: f.dueLabel, late: f.late),
      ],
      if (state.reminders.isNotEmpty) ...<Widget>[
        SectionHeading(tr('reminder.title'), count: state.reminders.length),
        for (final r in state.reminders) _ReminderTile(reminder: r, onDone: () => ref.read(todayProvider.notifier).dismissReminder(r.id), onOpen: r.taskId == null ? null : () => _open(r.taskId!)),
      ],
      if (a.pinned.isNotEmpty) ...<Widget>[
        SectionHeading(tr('pin.card.title'), count: a.pinned.length),
        for (final p in a.pinned) TaskTile(key: Key('pinned-${p.id}'), title: p.title, done: p.completed, priority: 'NORMAL', meta: p.projectName, pinned: true, canTick: false, onTap: () => _open(p.id)),
      ],
      if (a.projects.isNotEmpty) ...<Widget>[
        SectionHeading(tr('today.projects.title'), count: a.projects.length),
        for (final p in a.projects) _Plain(title: p.name, trailing: tr('today.projects.open', <String, Object?>{'n': p.openTasks}), sub: p.statusLabel),
      ],
      if (a.hasWeek) _Week(done: a.weekDone, total: a.weekTotal),
      if (a.unreadChat > 0) _Plain(title: tr('today.dash.unread'), trailing: '${a.unreadChat}', onTap: () => context.go('/')),
    ]);
  }

  Widget _row(TodayTask t) => TaskTile(
        key: Key('today-task-${t.id}'),
        tickKey: Key('tick-${t.id}'),
        title: t.title,
        done: false,
        priority: t.priority,
        meta: t.projectName,
        dueLabel: t.dueLabel,
        late: ref.read(todayProvider).answer?.overdue.any((o) => o.id == t.id) ?? false,
        canTick: t.editable,
        onTick: () => _tick(t.id),
        onTap: () => _open(t.id),
      );
}

/// «المهمّة الجاية»: the one task to do next, with its own «خلّصتها».
class _Mission extends ConsumerWidget {
  const _Mission({required this.task, required this.onOpen, required this.onDone});
  final TodayTask task;
  final VoidCallback onOpen;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Container(
      key: const Key('today-mission'),
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      decoration: BoxDecoration(color: c.surface1, border: Border.all(color: c.border, width: 0.5), borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Text(tr('today.mission.ribbon'), style: TextStyle(fontSize: 12, color: c.accent, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Text(task.title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: c.fg)),
            if (task.projectName.isNotEmpty || (task.dueLabel ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(<String>[task.projectName, task.dueLabel ?? ''].where((s) => s.isNotEmpty).join(' · '), style: TextStyle(fontSize: 12, color: c.fgMuted))),
            const SizedBox(height: 10),
            if (task.editable) FilledButton(key: const Key('mission-done'), onPressed: onDone, child: Text(tr('today.mission.done'))),
          ]),
        ),
      ),
    );
  }
}

class _Progress extends ConsumerWidget {
  const _Progress({required this.done, required this.total});
  final int done;
  final int total;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        Text(tr('today.tasks.progress', <String, Object?>{'done': done, 'total': total}), key: const Key('today-progress'), style: TextStyle(fontSize: 12, color: c.fgMuted)),
        const SizedBox(height: 4),
        LinearProgressIndicator(value: total == 0 ? 0 : done / total, minHeight: 4, backgroundColor: c.surface2, color: c.accent),
      ]),
    );
  }
}

class _Week extends ConsumerWidget {
  const _Week({required this.done, required this.total});
  final int done;
  final int total;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        Text(tr('today.dash.week'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.fgMuted)),
        const SizedBox(height: 4),
        Text(tr('today.dash.week_of', <String, Object?>{'done': done, 'total': total}), style: TextStyle(fontSize: 13, color: c.fg)),
        const SizedBox(height: 4),
        LinearProgressIndicator(value: total == 0 ? 0 : done / total, minHeight: 4, backgroundColor: c.surface2, color: c.ok),
      ]),
    );
  }
}

/// A line that says something and leads nowhere (or somewhere, when [onTap] is given).
class _Plain extends ConsumerWidget {
  const _Plain({required this.title, this.trailing, this.sub, this.late = false, this.onTap});
  final String title;
  final String? trailing;
  final String? sub;
  final bool late;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Material(
      color: c.surface,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.border, width: 0.5))),
          padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 16, 10),
          child: Row(children: <Widget>[
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: c.fg)),
                if (sub != null && sub!.isNotEmpty) Text(sub!, style: TextStyle(fontSize: 12, color: c.fgMuted)),
              ]),
            ),
            if (trailing != null && trailing!.isNotEmpty) Text(trailing!, style: TextStyle(fontSize: 12, color: late ? c.danger : c.fgMuted)),
          ]),
        ),
      ),
    );
  }
}

class _InboxTile extends StatelessWidget {
  const _InboxTile({required this.row, this.count});
  final InboxRow row;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final route = appRouteOf(row.href);
    return _Plain(title: row.title, sub: row.place, trailing: count != null && count! > 0 ? '$count' : null, onTap: route == null ? null : () => unawaited(context.push(route)));
  }
}

class _ReminderTile extends ConsumerWidget {
  const _ReminderTile({required this.reminder, required this.onDone, this.onOpen});
  final Reminder reminder;
  final VoidCallback onDone;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final when = DateTime.tryParse(reminder.dueAt);
    return Material(
      color: c.surface,
      child: InkWell(
        onTap: onOpen,
        child: Container(
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.border, width: 0.5))),
          padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 4, 4),
          child: Row(children: <Widget>[
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                Text(reminder.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: c.fg)),
                if (when != null) Text(reminder.fired ? tr('reminder.fired') : (dueChipOf(reminder.dueAt)?.label ?? ''), style: TextStyle(fontSize: 12, color: reminder.fired ? c.warn : c.fgMuted)),
              ]),
            ),
            TextButton(key: Key('reminder-done-${reminder.id}'), onPressed: onDone, child: Text(tr('reminder.done'))),
          ]),
        ),
      ),
    );
  }
}

/// «أضف مهمّة»: a line, a due day (none, today, tomorrow) and, when the site offers more than one project, where it lands.
class _QuickAdd extends ConsumerStatefulWidget {
  const _QuickAdd({required this.quick});
  final QuickAdd quick;

  @override
  ConsumerState<_QuickAdd> createState() => _QuickAddState();
}

class _QuickAddState extends ConsumerState<_QuickAdd> {
  final TextEditingController _text = TextEditingController();
  String _day = 'none';
  int _target = 0;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final title = _text.text.trim();
    final targets = widget.quick.targets;
    if (title.isEmpty || targets.isEmpty || _busy) return;
    setState(() => _busy = true);
    final target = targets[_target.clamp(0, targets.length - 1)];
    final due = switch (_day) { 'today' => widget.quick.dueToday, 'tomorrow' => widget.quick.dueTomorrow, _ => null };
    final failure = await ref.read(todayProvider.notifier).quickAdd(title, target, dueDate: due);
    if (!mounted) return;
    setState(() => _busy = false);
    if (failure != null) {
      toast(context, failure.message);
      return;
    }
    _text.clear();
    toast(context, tr('today.quick.added_in', <String, Object?>{'name': target.workspaceName}));
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    final targets = widget.quick.targets;
    if (targets.isEmpty) {
      return Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 0), child: Text(tr('today.quick.no_target_title'), style: TextStyle(fontSize: 13, color: c.fgMuted)));
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        TextField(
          key: const Key('quick-add-field'),
          controller: _text,
          textInputAction: TextInputAction.done,
          maxLength: 280,
          onSubmitted: (_) => _add(),
          decoration: InputDecoration(
            counterText: '',
            hintText: tr('today.quick.inline_placeholder'),
            suffixIcon: IconButton(key: const Key('quick-add-send'), tooltip: tr('today.quick.submit'), onPressed: _busy ? null : _add, icon: const Icon(Icons.add_circle)),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(spacing: 8, children: <Widget>[
          for (final d in const <String>['none', 'today', 'tomorrow'])
            ChoiceChip(
              key: Key('quick-day-$d'),
              label: Text(switch (d) { 'today' => tr('time.today'), 'tomorrow' => tr('time.tomorrow'), _ => tr('today.quick.no_date') }),
              selected: _day == d,
              onSelected: (_) => setState(() => _day = d),
            ),
        ]),
        if (targets.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: DropdownButton<int>(
              key: const Key('quick-target'),
              isExpanded: true,
              value: _target.clamp(0, targets.length - 1),
              hint: Text(tr('today.quick.choose_space')),
              items: <DropdownMenuItem<int>>[for (var i = 0; i < targets.length; i++) DropdownMenuItem<int>(value: i, child: Text(<String>[targets[i].workspaceName, targets[i].projectName].where((s) => s.isNotEmpty).join(' · ')))],
              onChanged: (i) => setState(() => _target = i ?? 0),
            ),
          ),
      ]),
    );
  }
}
