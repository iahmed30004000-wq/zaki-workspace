import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../theme/palettes.g.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/task_sheets.dart';
import '../../work/ui/work_widgets.dart';
import '../../work/work_state.dart' show dayText;
import '../projects_models.dart';
import '../projects_state.dart';
import 'projects_widgets.dart';

/// ONE PROJECT (F3): its head and progress, then three tabs — the boards (a tap opens one), the timeline as a list of dated work, the milestones.
class ProjectScreen extends ConsumerStatefulWidget {
  const ProjectScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<ProjectScreen> createState() => _ProjectScreenState();
}

class _ProjectScreenState extends ConsumerState<ProjectScreen> {
  String _tab = 'boards';

  ProjectController get _ctl => ref.read(projectProvider(widget.id).notifier);

  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => _ctl.refresh()));
  }

  void _show(String tab) {
    setState(() => _tab = tab);
    if (tab == 'timeline') unawaited(_ctl.loadTimeline());
    if (tab == 'milestones') unawaited(_ctl.loadMilestones());
  }

  Future<void> _addBoard() async {
    final name = await askText(context, title: tr('board.new'), hint: tr('board.name'), confirm: tr('board.create'));
    if (name == null || name.trim().isEmpty || !mounted) return;
    final out = await _ctl.addBoard(name);
    if (!mounted) return;
    if (!out.ok) {
      toastFailure(context, out.failure!);
    } else if (out.id != null && out.id!.isNotEmpty) {
      unawaited(context.push('/board/${out.id}'));
    }
  }

  Future<void> _addMilestone() async {
    final name = await askText(context, title: tr('milestones.new'), hint: tr('milestones.namePlaceholder'), confirm: tr('milestones.create'));
    if (name == null || name.trim().isEmpty || !mounted) return;
    final now = DateTime.now();
    final picked = await showDatePicker(context: context, initialDate: now, firstDate: DateTime(now.year - 1), lastDate: DateTime(now.year + 5), helpText: tr('milestones.target'), cancelText: tr('milestones.noDate'));
    if (!mounted) return;
    final out = await _ctl.addMilestone(name, picked == null ? null : dayText(picked));
    if (!mounted || out.ok) return;
    toastFailure(context, out.failure!);
  }

  Future<void> _toggle(Milestone m) async {
    final out = await _ctl.toggleMilestone(m);
    if (mounted && !out.ok) toastFailure(context, out.failure!);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(projectProvider(widget.id));
    final c = ref.zk;
    final data = state.data;
    final p = data?.project;
    return Scaffold(
      appBar: AppBar(leading: backButton(context, const Key('project-back'), () => context.canPop() ? context.pop() : context.go('/projects')), title: Text(p?.name ?? '')),
      body: state.closed
          ? CenterNote(state.failure?.status == 404 ? tr('project.not_found') : tr('section.view_denied'))
          : p == null
              ? (state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => _ctl.refresh()) : CenterNote(tr('chath.loading')))
              : Column(children: <Widget>[
                  if (state.failure != null && state.failure!.offline) QuietBar(state.failure!.message),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                      Row(children: <Widget>[
                        Text(statusText(p.status), key: const Key('project-status'), style: TextStyle(fontSize: 13, color: statusColor(c, p.status), fontWeight: FontWeight.w600)),
                        if (dayWords(p.targetDate) != null) Padding(padding: const EdgeInsetsDirectional.only(start: 12), child: Text(tr('proj.dueLine', <String, Object?>{'date': dayWords(p.targetDate)}), style: TextStyle(fontSize: 12, color: c.fgMuted))),
                      ]),
                      if ((p.description ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(p.description!, style: TextStyle(fontSize: 13, color: c.fg))),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(value: p.pct / 100, minHeight: 4, backgroundColor: c.surface2, color: c.ok),
                      const SizedBox(height: 2),
                      Text(tr('proj.progressLine', <String, Object?>{'open': p.open, 'done': p.done, 'pct': p.pct}), key: const Key('project-progress'), style: TextStyle(fontSize: 12, color: c.fgMuted)),
                    ]),
                  ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(children: <Widget>[
                      for (final t in <String>['boards', 'timeline', if (p.milestonesOn) 'milestones'])
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: ChoiceChip(key: Key('project-tab-$t'), label: Text(tr(switch (t) { 'timeline' => 'projpage.tab.timeline', 'milestones' => 'milestones.title', _ => 'projpage.settings.boards' })), selected: _tab == t, onSelected: (_) => _show(t)),
                        ),
                    ]),
                  ),
                  Expanded(child: RefreshIndicator(onRefresh: () => _ctl.refresh(), child: _tabBody(p, data!, c))),
                ]),
    );
  }

  Widget _tabBody(ProjectAnswer p, ProjectData data, ZkColors c) {
    if (_tab == 'timeline') {
      final t = data.timeline;
      if (t == null) return ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[SizedBox(height: 240, child: CenterNote(tr('chath.loading')))]);
      if (t.tasks.isEmpty && t.milestones.isEmpty) return ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[SizedBox(height: 240, child: CenterNote(tr('timeline.empty')))]);
      final rows = <Widget>[
        for (final m in t.milestones) ListRow(key: Key('timeline-ms-${m.id}'), leading: Icon(Icons.flag_outlined, color: c.accent), title: m.name, sub: dayWords(m.targetDate), trailing: Text(tr(m.done ? 'milestones.done' : 'milestones.open'), style: TextStyle(fontSize: 12, color: c.fgMuted))),
        for (final k in t.tasks)
          ListRow(
            key: Key('timeline-task-${k.id}'),
            leading: Icon(k.done ? Icons.check_circle : Icons.radio_button_unchecked, color: k.done ? c.ok : c.fgMuted),
            title: k.title,
            sub: <String>[dayWords(k.start) ?? '', dayWords(k.end) ?? '', k.assignee ?? ''].where((s) => s.isNotEmpty).join(' → '),
            onTap: () => context.push('/task/${k.id}'),
          ),
        if (t.undated.isNotEmpty) ...<Widget>[
          Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 4), child: Text(tr('timeline.undated'), style: TextStyle(fontSize: 12, color: c.fgMuted))),
          for (final u in t.undated) ListRow(key: Key('undated-${u['id']}'), title: '${u['title'] ?? ''}', onTap: () => context.push('/task/${u['id']}')),
        ],
      ];
      return ListView(key: const Key('timeline-list'), physics: const AlwaysScrollableScrollPhysics(), children: rows);
    }
    if (_tab == 'milestones') {
      final ms = data.milestones;
      return ListView(key: const Key('milestones-list'), physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[
        if (ms == null) SizedBox(height: 240, child: CenterNote(tr('chath.loading')))
        else if (ms.isEmpty) SizedBox(height: 200, child: CenterNote(tr('milestones.empty'))),
        for (final m in ms ?? const <Milestone>[])
          ListRow(
            key: Key('milestone-${m.id}'),
            leading: IconButton(key: Key('milestone-toggle-${m.id}'), tooltip: tr(m.done ? 'milestones.markOpen' : 'milestones.markDone'), onPressed: p.canEditMilestones ? () => _toggle(m) : null, icon: Icon(m.done ? Icons.check_circle : Icons.radio_button_unchecked, color: m.done ? c.ok : c.fgMuted)),
            title: m.name,
            sub: <String>[dayWords(m.targetDate) ?? tr('milestones.noDate'), if (m.openTasks > 0) tr('milestones.openTasks', <String, Object?>{'n': m.openTasks})].join(' · '),
            trailing: m.overdue ? Text(tr('milestones.overdue'), style: TextStyle(fontSize: 12, color: c.danger)) : null,
          ),
        if (p.canEditMilestones) Padding(padding: const EdgeInsets.all(12), child: OutlinedButton.icon(key: const Key('milestone-new'), onPressed: _addMilestone, icon: const Icon(Icons.add), label: Text(tr('milestones.new')))),
      ]);
    }
    return ListView(key: const Key('boards-list'), physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[
      if (p.boards.isEmpty) SizedBox(height: 200, child: CenterNote(tr('board.empty'))),
      for (final b in p.boards) ListRow(key: Key('board-${b.id}'), leading: Icon(Icons.view_kanban_outlined, color: c.accent), title: b.name, sub: tr('work.inbox.line', <String, Object?>{'tasks': b.tasks}), onTap: () => context.push('/board/${b.id}')),
      if (p.canEdit) Padding(padding: const EdgeInsets.all(12), child: OutlinedButton.icon(key: const Key('board-new'), onPressed: _addBoard, icon: const Icon(Icons.add), label: Text(tr('board.new')))),
    ]);
  }
}
