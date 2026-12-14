import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../filters/filter_bar.dart';
import '../../filters/filter_state.dart';
import '../../filters/glass_search.dart';
import '../../filters/list_filter.dart';
import '../../filters/list_specs.dart';
import '../../i18n/dates.dart';
import '../../i18n/i18n.dart';
import '../../theme/glass.dart';
import '../../theme/glass_head.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/task_sheets.dart';
import '../../work/ui/work_widgets.dart';
import '../projects_models.dart';
import '../projects_state.dart';
import 'projects_widgets.dart';

/// «المشاريع» (F3): the projects of the space the person is in, the space's quick-task inbox first; «مشروع جديد» where the site allows it.
///
/// In glass (step 7c): the head is the chat list's — the way back, the title with the space's name, the filter and the search in ONE glass pill (the
/// search opens as a glass field in the title's place) — and «مشروع جديد» is the round accent button at the bottom. The rows are the site's cards
/// drawn as a list (D1): the inbox pinned on top with its own mark, then each project with its letter, its state, what it is about, its numbers and
/// who made it when.
class ProjectsScreen extends ConsumerStatefulWidget {
  const ProjectsScreen({super.key});

  @override
  ConsumerState<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends ConsumerState<ProjectsScreen> with GlassListSearch<ProjectsScreen> {
  @override
  String get searchFilterKey => projectsSpec.key;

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
    final filter = ref.watch(filterProvider(projectsSpec.key));
    // the words can be cleared from elsewhere («امسح الفلتر» of an empty answer), or arrive once the kept filter is read from the phone: the field
    // shows what the filter holds, and opens for words that hide rows
    followSearchWords();
    final all = a?.projects ?? const <ProjectRow>[];
    final shown = applyFilter(all, filter, projectsSpec);
    final canFilter = a != null && a.spaceId != null && a.projects.isNotEmpty;
    final canCreate = a != null && a.canCreate;
    final bottom = MediaQuery.paddingOf(context).bottom;
    // the last row stops above «مشروع جديد»
    final pad = EdgeInsets.only(bottom: bottom + (canCreate ? ProjectsLook.create + 32 : 24));
    Widget room(Widget note) => ListView(physics: const AlwaysScrollableScrollPhysics(), padding: pad, children: <Widget>[SizedBox(height: 320, child: note)]);
    return Scaffold(
      backgroundColor: c.surface,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: <Widget>[
            Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                  // the way back, the title with the space after a dot, and the filter and the search in one pill at the end (the chat list's
                  // head); while searching the field takes the title's place, and the way back stays where it was
                  child: GlassListHead(
                    backKey: const Key('projects-back'),
                    onBack: () => context.canPop() ? context.pop() : context.go('/me'),
                    titleKey: const Key('projects-title'),
                    title: tr('nav.projects'),
                    sub: a?.spaceName,
                    pill: <Widget>[
                      if (canFilter && canFilterBeyondText(projectsSpec)) FilterPillButton<ProjectRow>(spec: projectsSpec, items: all),
                      PillIcon(key: const Key('projects-search-toggle'), icon: Icons.search_rounded, label: tr('appshell.filter.search'), onPressed: openSearch),
                    ],
                    search: searching ? searchPill(pillKey: const Key('projects-search-pill'), closeKey: const Key('projects-search-toggle')) : null,
                  ),
                ),
                if (filter.hidesMore) FilterOnNote(filterKey: projectsSpec.key),
                if (state.failure != null && state.failure!.offline && a != null) QuietBar(state.failure!.message),
                Expanded(
                  child: state.closed
                      ? CenterNote(tr('section.view_denied'))
                      : a == null
                          ? (state.loaded && state.failure != null
                              ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => ref.read(projectsProvider.notifier).refresh())
                              : const LoadingNote())
                          : RefreshIndicator(
                              onRefresh: () => ref.read(projectsProvider.notifier).refresh(),
                              child: a.spaceId == null
                                  ? room(CenterNote(tr('proj.noWorkspaces'), hint: tr('proj.noWorkspacesHint')))
                                  : a.projects.isEmpty && a.inboxes.isEmpty
                                      ? room(CenterNote(tr('proj.emptyTitle'), hint: tr('proj.emptyHint')))
                                      : shown.isEmpty && a.inboxes.isEmpty
                                          ? const FilterNoResult(filterKey: 'projects')
                                          : ListView(
                                              key: const Key('projects-list'),
                                              physics: const AlwaysScrollableScrollPhysics(),
                                              padding: pad,
                                              children: <Widget>[
                                                for (final p in a.inboxes) _InboxTile(key: Key('project-${p.id}'), inbox: p, onTap: () => context.push('/project/${p.id}')),
                                                for (final p in shown) _ProjectTile(key: Key('project-${p.id}'), project: p, onTap: () => context.push('/project/${p.id}')),
                                              ],
                                            ),
                            ),
                ),
              ],
            ),
            // «مشروع جديد»: the round accent button at the bottom, at the end of the line (the left in Arabic)
            if (canCreate)
              PositionedDirectional(
                end: 16,
                bottom: bottom + 16,
                child: GlassButton(
                  key: const Key('project-new'),
                  icon: Icons.add_rounded,
                  label: tr('proj.new'),
                  size: ProjectsLook.create,
                  iconSize: 28,
                  tone: GlassTone.accent,
                  onPressed: _create,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The measures of the projects' screens (step 7c).
abstract final class ProjectsLook {
  /// «مشروع جديد»: the round accent button at the bottom (the size of Material's floating button).
  static const double create = 56;

  /// The mark at the start of a row: a project's folder, the inbox's tray, a board's columns.
  static const double mark = 44;
}

/// «أنشأها أحمد · 25 تشرين الثاني 14:30» (the site's `task.created_line`), «انعملت …» without a name, the name alone without a time; '' for neither.
String createdLine(String? at, String? by) {
  final when = fmtStamp(at);
  final who = by ?? '';
  if (who.isEmpty) return when.isEmpty ? '' : tr('task.created_at', <String, Object?>{'when': when});
  return when.isEmpty ? '${tr('mytasks.panel.creator')} $who' : tr('task.created_line', <String, Object?>{'name': who, 'when': when});
}

/// The space's quick-task inbox, pinned on top (the site's accent card): its tray, its name and what it is for, «مثبّت» and its count.
class _InboxTile extends ConsumerWidget {
  const _InboxTile({super.key, required this.inbox, required this.onTap});
  final ProjectRow inbox;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return _Row(
      onTap: onTap,
      mark: Container(
        width: ProjectsLook.mark,
        height: ProjectsLook.mark,
        decoration: BoxDecoration(shape: BoxShape.circle, color: c.surface2),
        child: Icon(Icons.inbox_rounded, size: 22, color: c.accent),
      ),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(child: Text(tr('work.inbox.name'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: c.fg))),
            const SizedBox(width: 8),
            StateCapsule(key: Key('inbox-pinned-${inbox.id}'), text: tr('work.inbox.pinned'), color: c.accent),
          ],
        ),
        Padding(padding: const EdgeInsets.only(top: 2), child: Text(tr('work.inbox.hint'), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: c.fgMuted))),
        Padding(padding: const EdgeInsets.only(top: 4), child: Text(tr('work.inbox.line', <String, Object?>{'tasks': inbox.tasks}), style: TextStyle(fontSize: 13, color: c.fgMuted))),
      ],
    );
  }
}

/// One project (the site's card as a row): its letter on its colour, its name and its state, what it is about, its tasks, boards and day, who made it when.
class _ProjectTile extends ConsumerWidget {
  const _ProjectTile({super.key, required this.project, required this.onTap});
  final ProjectRow project;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final p = project;
    final due = dayWords(p.targetDate);
    final made = createdLine(p.createdAt, p.createdByName);
    final about = p.description ?? '';
    return _Row(
      onTap: onTap,
      // a quiet mark, as every row of the list (D1: the accent is for the button, the links and the selection)
      mark: RowMark(icon: Icons.folder_rounded, color: c.fgMuted, size: ProjectsLook.mark),
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(child: Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: c.fg))),
            const SizedBox(width: 8),
            StateCapsule(key: Key('project-state-${p.id}'), text: statusText(p.status), color: statusColor(c, p.status)),
          ],
        ),
        if (about.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 2), child: Text(about, key: Key('project-about-${p.id}'), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: c.fgMuted))),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            <String>[tr('proj.cardLine', <String, Object?>{'tasks': p.tasks, 'boards': p.boards}), if (due != null) tr('proj.dueLine', <String, Object?>{'date': due})].join(' · '),
            style: TextStyle(fontSize: 13, color: c.fgMuted),
          ),
        ),
        if (made.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(made, key: Key('project-created-${p.id}'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: c.fgMuted))),
      ],
    );
  }
}

/// A full-width row of the list with a thin line under it (D1: lists, not cards): a mark at the start, then the row's lines, and «‹» at the end.
class _Row extends ConsumerWidget {
  const _Row({required this.mark, required this.children, required this.onTap});
  final Widget mark;
  final List<Widget> children;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Material(
      color: c.surface,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.border, width: 0.5))),
          padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 10, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              mark,
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children)),
              // the row opens a page: «‹», where the reading goes, level with the mark
              const SizedBox(width: 4),
              const SizedBox(height: ProjectsLook.mark, child: Center(child: RowChevron())),
            ],
          ),
        ),
      ),
    );
  }
}
