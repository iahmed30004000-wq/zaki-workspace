import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../filters/filter_bar.dart';
import '../../filters/filter_state.dart';
import '../../filters/list_filter.dart';
import '../../filters/list_specs.dart';
import '../../i18n/i18n.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/task_sheets.dart';
import '../../work/ui/work_widgets.dart';
import '../projects_models.dart';
import '../projects_state.dart';
import 'projects_widgets.dart';

/// «المشاريع» (F3): the projects of the space the person is in, the space's quick-task inbox first; «مشروع جديد» where the site allows it.
class ProjectsScreen extends ConsumerStatefulWidget {
  const ProjectsScreen({super.key});

  @override
  ConsumerState<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends ConsumerState<ProjectsScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => ref.read(projectsProvider.notifier).refresh()));
  }

  Future<void> _create() async {
    final name = await askText(context, title: tr('proj.new'), hint: tr('proj.name'), confirm: tr('proj.create'));
    if (name == null || name.trim().isEmpty || !mounted) return;
    final out = await ref.read(projectsProvider.notifier).create(name);
    if (!mounted) return;
    if (!out.ok) {
      toastFailure(context, out.failure!);
    } else if (out.id != null && out.id!.isNotEmpty) {
      unawaited(context.push('/project/${out.id}'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(projectsProvider);
    final c = ref.zk;
    final a = state.data;
    final shown = a == null ? const <ProjectRow>[] : applyFilter(a.projects, ref.watch(filterProvider(projectsSpec.key)), projectsSpec);
    return Scaffold(
      appBar: AppBar(leading: backButton(context, const Key('projects-back'), () => context.canPop() ? context.pop() : context.go('/me')), title: Text(tr('nav.projects'))),
      floatingActionButton: a != null && a.canCreate ? FloatingActionButton(key: const Key('project-new'), tooltip: tr('proj.new'), onPressed: _create, child: const Icon(Icons.add)) : null,
      body: Column(children: <Widget>[
        if (a != null && a.spaceId != null && a.projects.isNotEmpty) FilterBar<ProjectRow>(spec: projectsSpec, items: a.projects),
        if (state.failure != null && state.failure!.offline && a != null) QuietBar(state.failure!.message),
        Expanded(
          child: state.closed
              ? CenterNote(tr('section.view_denied'))
              : a == null
                  ? (state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => ref.read(projectsProvider.notifier).refresh()) : CenterNote(tr('chath.loading')))
                  : RefreshIndicator(
                      onRefresh: () => ref.read(projectsProvider.notifier).refresh(),
                      child: a.spaceId == null
                          ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[SizedBox(height: 320, child: CenterNote(tr('proj.noWorkspaces'), hint: tr('proj.noWorkspacesHint')))])
                          : a.projects.isEmpty && a.inboxes.isEmpty
                              ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[SizedBox(height: 320, child: CenterNote(tr('proj.emptyTitle'), hint: tr('proj.emptyHint')))])
                              : shown.isEmpty && a.inboxes.isEmpty
                              ? const FilterNoResult(filterKey: 'projects')
                              : ListView(key: const Key('projects-list'), physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[
                                  if (a.spaceName != null) Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4), child: Text(a.spaceName!, style: TextStyle(fontSize: 13, color: c.fgMuted))),
                                  for (final p in a.inboxes)
                                    ListRow(
                                      key: Key('project-${p.id}'),
                                      leading: Icon(Icons.inbox_outlined, color: c.accent),
                                      title: tr('work.inbox.name'),
                                      sub: tr('work.inbox.line', <String, Object?>{'tasks': p.tasks}),
                                      trailing: Icon(Icons.push_pin, size: 14, color: c.fgMuted),
                                      onTap: () => context.push('/project/${p.id}'),
                                    ),
                                  for (final p in shown)
                                    ListRow(
                                      key: Key('project-${p.id}'),
                                      title: p.name,
                                      sub: <String>[tr('proj.cardLine', <String, Object?>{'tasks': p.tasks, 'boards': p.boards}), if (dayWords(p.targetDate) != null) tr('proj.dueLine', <String, Object?>{'date': dayWords(p.targetDate)})].join(' · '),
                                      trailing: Text(statusText(p.status), style: TextStyle(fontSize: 12, color: statusColor(c, p.status))),
                                      onTap: () => context.push('/project/${p.id}'),
                                    ),
                                ]),
                    ),
        ),
      ]),
    );
  }
}
