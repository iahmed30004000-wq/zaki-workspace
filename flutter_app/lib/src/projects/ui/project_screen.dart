import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../theme/glass_head.dart';
import '../../theme/glass_page.dart';
import '../../theme/glass_tabs.dart';
import '../../theme/palettes.g.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/task_sheets.dart';
import '../../work/ui/work_widgets.dart';
import '../../work/work_state.dart' show dayText;
import '../projects_models.dart';
import '../projects_state.dart';
import 'projects_widgets.dart';

/// ONE PROJECT (F3): its head and progress, then three tabs — the boards (a tap opens one), the timeline as a list of dated work, the milestones.
///
/// In glass (step 7c): the head floats over the page as one task's does — the way back and ONE pill with the project's name and its space — and is
/// pinned at the top while the page runs under it. Under it: the state and the day as solid capsules, what it is about, the progress bar, the tabs in
/// one glass strip (the «مهامي» strip), and the tab's rows as a list with their marks; «لوحة جديدة» and «معلم جديد» are the last row of their list.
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

  void _back() => context.canPop() ? context.pop() : context.go('/projects');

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
    final picked = await showDatePicker(context: context, initialDate: now, firstDate: DateTime(now.year - 1), lastDate: DateTime(now.year + 5), helpText: tr('milestones.target'), cancelText: tr('milestones.noDate'), builder: keepPickerSize);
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
    final p = state.closed ? null : data?.project;
    final offline = state.failure != null && state.failure!.offline && p != null;
    final head = Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          GlassPageHead(
            backKey: const Key('project-back'),
            onBack: _back,
            title: p?.name,
            sub: p?.workspaceName,
            identityKey: const Key('project-identity'),
            subKey: const Key('project-space'),
          ),
          if (offline)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: ClipRRect(borderRadius: BorderRadius.circular(12), child: QuietBar(state.failure!.message)),
            ),
        ],
      ),
    );
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: c.surface,
      // the page starts under the phone's clock: nothing runs behind the clock, only behind the glass
      body: SafeArea(
        bottom: false,
        // one page from the first frame: the head floats over it and the boards run under its glass; it is measured while the project is on
        // its way, so the project lands below it, and a row brought into sight stops below it
        child: GlassHeadedPage(
          scrollKey: const Key('project-body'),
          head: head,
          onRefresh: () => _ctl.refresh(),
          slivers: p != null
              ? <Widget>[
                  SliverToBoxAdapter(child: _summary(p, c)),
                  ..._tabBody(p, data!, c),
                  SliverToBoxAdapter(child: SizedBox(height: bottom + 24)),
                ]
              : <Widget>[
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: state.closed
                        ? CenterNote(state.failure?.status == 404 ? tr('project.not_found') : tr('section.view_denied'))
                        : state.loaded && state.failure != null
                            ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => _ctl.refresh())
                            : const LoadingNote(),
                  ),
                ],
        ),
      ),
    );
  }

  /// Under the head: the state and the day, what the project is about, its progress, and the tabs.
  Widget _summary(ProjectAnswer p, ZkColors c) {
    final due = dayWords(p.targetDate);
    final about = p.description ?? '';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              StateCapsule(key: const Key('project-status'), text: statusText(p.status), color: statusColor(c, p.status)),
              if (due != null) StateCapsule(key: const Key('project-due'), text: tr('proj.dueLine', <String, Object?>{'date': due}), color: c.fgMuted),
            ],
          ),
          if (about.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(about, key: const Key('project-about'), style: TextStyle(fontSize: 15, height: 1.5, color: c.fg)),
            ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(key: const Key('project-bar'), value: (p.pct / 100).clamp(0.0, 1.0), minHeight: 6, backgroundColor: c.surface2, color: c.ok),
          ),
          const SizedBox(height: 6),
          Text(tr('proj.progressLine', <String, Object?>{'open': p.open, 'done': p.done, 'pct': p.pct}), key: const Key('project-progress'), style: TextStyle(fontSize: 13, color: c.fgMuted)),
          const SizedBox(height: 16),
          GlassTabStrip(
            key: const Key('project-tabs'),
            children: <Widget>[
              for (final t in <String>['boards', 'timeline', if (p.milestonesOn) 'milestones'])
                GlassTab(
                  key: Key('project-tab-$t'),
                  label: tr(switch (t) { 'timeline' => 'projpage.tab.timeline', 'milestones' => 'milestones.title', _ => 'projpage.settings.boards' }),
                  count: t == 'boards' ? p.boards.length : 0,
                  selected: _tab == t,
                  onTap: () => _show(t),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// The chosen tab's rows, as slivers of the one page.
  List<Widget> _tabBody(ProjectAnswer p, ProjectData data, ZkColors c) {
    // at least [height], and as tall as its words: large letters on a narrow phone take more lines, and they are never cut
    Widget note(Widget child, {double height = 200}) => SliverToBoxAdapter(child: ConstrainedBox(constraints: BoxConstraints(minHeight: height), child: child));
    if (_tab == 'timeline') {
      final t = data.timeline;
      if (t == null) return <Widget>[note(const LoadingNote(), height: 240)];
      if (t.tasks.isEmpty && t.milestones.isEmpty && t.undated.isEmpty) return <Widget>[note(CenterNote(tr('timeline.empty')), height: 240)];
      return <Widget>[
        // nothing dated: the site says the timeline is empty, and lists the tasks without a day under it
        if (t.tasks.isEmpty && t.milestones.isEmpty) note(CenterNote(tr('timeline.empty'), key: const Key('timeline-empty')), height: 120),
        SliverList.list(
          key: const Key('timeline-list'),
          children: <Widget>[
            for (final m in t.milestones)
              ListRow(
                key: Key('timeline-ms-${m.id}'),
                leading: RowMark(icon: Icons.flag_rounded, color: c.fgMuted),
                title: m.name,
                sub: dayWords(m.targetDate),
                trailing: StateCapsule(text: tr(m.done ? 'milestones.done' : 'milestones.open'), color: m.done ? c.ok : c.fgMuted),
              ),
            for (final k in t.tasks)
              ListRow(
                key: Key('timeline-task-${k.id}'),
                leading: RowMark(icon: k.done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: k.done ? c.ok : c.fgMuted),
                title: k.title,
                titleColor: k.done ? c.fgMuted : null,
                sub: <String>[dayWords(k.start) ?? '', dayWords(k.end) ?? '', k.assignee ?? ''].where((s) => s.isNotEmpty).join(' → '),
                trailing: const RowChevron(),
                onTap: () => context.push('/task/${k.id}'),
              ),
            if (t.undated.isNotEmpty) ...<Widget>[
              SectionHeading(tr('timeline.undated')),
              for (final u in t.undated)
                ListRow(
                  key: Key('undated-${u['id']}'),
                  leading: RowMark(icon: Icons.event_busy_rounded, color: c.fgMuted),
                  title: '${u['title'] ?? ''}',
                  trailing: const RowChevron(),
                  onTap: () => context.push('/task/${u['id']}'),
                ),
            ],
          ],
        ),
      ];
    }
    if (_tab == 'milestones') {
      final ms = data.milestones;
      return <Widget>[
        if (ms == null) note(const LoadingNote(), height: 240) else if (ms.isEmpty) note(CenterNote(tr('milestones.empty'))),
        SliverList.list(
          key: const Key('milestones-list'),
          children: <Widget>[
            for (final m in ms ?? const <Milestone>[])
              ListRow(
                key: Key('milestone-${m.id}'),
                leading: IconButton(
                  key: Key('milestone-toggle-${m.id}'),
                  tooltip: tr(m.done ? 'milestones.markOpen' : 'milestones.markDone'),
                  onPressed: p.canEditMilestones ? () => _toggle(m) : null,
                  icon: Icon(m.done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, size: 26, color: m.done ? c.ok : c.fgMuted),
                ),
                title: m.name,
                strong: true,
                titleColor: m.done ? c.fgMuted : null,
                sub: <String>[dayWords(m.targetDate) ?? tr('milestones.noDate'), if (m.openTasks > 0) tr('milestones.openTasks', <String, Object?>{'n': m.openTasks})].join(' · '),
                trailing: m.overdue ? StateCapsule(key: Key('milestone-late-${m.id}'), text: tr('milestones.overdue'), color: c.danger) : null,
              ),
            if (p.canEditMilestones) AddRow(key: const Key('milestone-new'), label: tr('milestones.new'), onTap: _addMilestone),
          ],
        ),
      ];
    }
    return <Widget>[
      if (p.boards.isEmpty) note(CenterNote(tr('board.empty'))),
      SliverList.list(
        key: const Key('boards-list'),
        children: <Widget>[
          for (final b in p.boards)
            ListRow(
              key: Key('board-${b.id}'),
              leading: RowMark(icon: Icons.view_kanban_rounded, color: c.fgMuted),
              title: b.name,
              strong: true,
              sub: tr('work.inbox.line', <String, Object?>{'tasks': b.tasks}),
              trailing: const RowChevron(),
              onTap: () => context.push('/board/${b.id}'),
            ),
          if (p.canEdit) AddRow(key: const Key('board-new'), label: tr('board.new'), onTap: _addBoard),
        ],
      ),
    ];
  }
}
