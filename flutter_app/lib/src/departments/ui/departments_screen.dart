import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../filters/filter_bar.dart';
import '../../filters/filter_state.dart';
import '../../filters/list_filter.dart';
import '../../filters/list_specs.dart';
import '../../i18n/i18n.dart';
import '../../projects/ui/projects_widgets.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/work_widgets.dart';
import '../departments_state.dart';
import '../../theme/glass_head.dart';
import '../../theme/sheets.dart';

/// «الأقسام» (F6o): each department with its people and the site's numbers (people, projects, open and late tasks, open tickets). A tap lists its people. Read only:
/// creating, renaming and deleting a department stay on the site.
class DepartmentsScreen extends ConsumerStatefulWidget {
  const DepartmentsScreen({super.key});

  @override
  ConsumerState<DepartmentsScreen> createState() => _DepartmentsScreenState();
}

class _DepartmentsScreenState extends ConsumerState<DepartmentsScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => ref.read(departmentsProvider.notifier).refresh()));
  }

  void _people(Department d) {
    final c = ref.zk;
    unawaited(showZkSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
          child: ListView(key: Key('department-people-${d.id}'), shrinkWrap: true, children: <Widget>[
            Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: Text('${d.emoji} ${d.name}'.trim(), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: c.fg))),
            if (d.members.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(tr('dept.noMembers'), style: TextStyle(color: c.fgMuted))),
            for (final m in d.members) ListRow(key: Key('dept-member-${m.id}'), title: m.name, sub: <String>[if ((m.jobTitle ?? '').isNotEmpty) m.jobTitle!, if (m.id == d.leadId) tr('dept.lead')].join(' · ')),
          ]),
        ),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(departmentsProvider);
    final c = ref.zk;
    final all = state.data;
    final shown = all == null ? const <Department>[] : applyFilter(all, ref.watch(filterProvider(departmentsSpec.key)), departmentsSpec);
    return Scaffold(
      appBar: GlassHeadBar(head: GlassListHead(backKey: const Key('departments-back'), onBack: () => context.canPop() ? context.pop() : context.go('/me'), title: tr('dept.title'))),
      body: Column(children: <Widget>[
        if (all != null && all.isNotEmpty) FilterBar<Department>(spec: departmentsSpec, items: all),
        if (state.failure != null && state.failure!.offline && all != null) QuietBar(state.failure!.message),
        Expanded(
          child: state.closed
              ? CenterNote(tr('section.view_denied'))
              : all == null
                  ? (state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => ref.read(departmentsProvider.notifier).refresh()) : const LoadingNote())
                  : RefreshIndicator(
                      onRefresh: () => ref.read(departmentsProvider.notifier).refresh(),
                      child: all.isEmpty
                          ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[SizedBox(height: 320, child: CenterNote(tr('dept.noDepartments')))])
                          : shown.isEmpty
                              ? const FilterNoResult(filterKey: 'departments')
                              : ListView(key: const Key('departments-list'), physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[
                                  for (final d in shown)
                                    ListRow(
                                      key: Key('department-${d.id}'),
                                      leading: CircleAvatar(radius: 18, backgroundColor: c.surface2, child: Text(d.emoji.isNotEmpty ? d.emoji : (d.name.isEmpty ? '' : d.name.characters.first), style: TextStyle(color: c.fg))),
                                      title: d.name,
                                      sub: <String>[tr('dept.stat.members', <String, Object?>{'n': d.members.length}), tr('dept.stat.projects', <String, Object?>{'n': d.projects}), tr('dept.stat.open', <String, Object?>{'n': d.open}), tr('dept.stat.overdue', <String, Object?>{'n': d.overdue}), tr('dept.stat.tickets', <String, Object?>{'n': d.tickets})].join(' · '),
                                      trailing: d.overdue > 0 ? Icon(Icons.warning_amber_rounded, size: 18, color: c.warn) : null,
                                      onTap: () => _people(d),
                                    ),
                                ]),
                    ),
        ),
      ]),
    );
  }
}
