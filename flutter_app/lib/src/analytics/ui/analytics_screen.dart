import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../projects/ui/projects_widgets.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/work_widgets.dart';
import '../analytics_state.dart';

const List<String> _priorities = <String>['URGENT', 'HIGH', 'NORMAL', 'LOW', 'NONE'];
const List<String> _ideaStatuses = <String>['NEW', 'UNDER_REVIEW', 'PLANNING', 'LAUNCHED', 'REJECTED'];

/// «التقارير» (F6p): the numbers the site's report draws, the same ones (the site counts them), read only. Tasks by state, the next seven days, open tasks by priority,
/// each person's open work and the ideas by status. ⚠️ The workload names the staff, so it is read live and never kept on the phone; an external partner and a person
/// without the reports box get the site's «not here» note.
class AnalyticsScreen extends ConsumerStatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  ConsumerState<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends ConsumerState<AnalyticsScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => ref.read(analyticsProvider.notifier).refresh()));
  }

  Widget _stat(String key, String label, int value, {String? hint, Color? color}) {
    final c = ref.zk;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(children: <Widget>[
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Text(label, style: TextStyle(color: c.fg)),
            if (hint != null) Text(hint, style: TextStyle(fontSize: 12, color: c.fgMuted)),
          ]),
        ),
        Text('$value', key: Key(key), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: color ?? c.fg)),
      ]),
    );
  }

  Widget _bar(String label, int n, int max, {Key? key}) {
    final c = ref.zk;
    return Padding(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(children: <Widget>[
        SizedBox(width: 110, child: Text(label, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: c.fg))),
        Expanded(child: LinearProgressIndicator(value: max == 0 ? 0 : n / max, color: c.accent, backgroundColor: c.surface2, minHeight: 6)),
        SizedBox(width: 36, child: Text('$n', textAlign: TextAlign.end, style: TextStyle(fontSize: 13, color: c.fgMuted))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(analyticsProvider);
    final c = ref.zk;
    final a = state.data;
    return Scaffold(
      appBar: AppBar(leading: backButton(context, const Key('analytics-back'), () => context.canPop() ? context.pop() : context.go('/me')), title: Text(tr('analytics.title'))),
      body: state.closed
          ? CenterNote(tr('section.view_denied'))
          : a == null
              ? (state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => ref.read(analyticsProvider.notifier).refresh()) : const LoadingNote())
              : RefreshIndicator(
                  onRefresh: () => ref.read(analyticsProvider.notifier).refresh(),
                  child: ListView(key: const Key('analytics-list'), physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 24), children: <Widget>[
                    if (state.failure != null && state.failure!.offline) QuietBar(state.failure!.message),
                    _stat('stat-total', tr('analytics.totalTasks'), a.total, hint: tr('analytics.totalTasksHint')),
                    _stat('stat-open', tr('analytics.openTasks'), a.open),
                    _stat('stat-completed', tr('analytics.completed'), a.completed, hint: tr('analytics.completionRate', <String, Object?>{'rate': a.completionRate ?? 0})),
                    _stat('stat-overdue', tr('analytics.overdue'), a.overdue, hint: a.overdue > 0 ? tr('analytics.overdueNote') : tr('analytics.allGood'), color: a.overdue > 0 ? c.warn : c.ok),
                    _stat('stat-created30', tr('analytics.created30'), a.created30),
                    _stat('stat-completed30', tr('analytics.completed30'), a.completed30),
                    _stat('stat-upcoming7', tr('analytics.upcoming7'), a.upcoming7),
                    SectionHeading(tr('analytics.openByPriority')),
                    if (a.open == 0) Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4), child: Text(tr('analytics.noOpen'), style: TextStyle(color: c.fgMuted))),
                    if (a.open > 0)
                      for (final p in _priorities) _bar(priorityText(p), a.byPriority[p] ?? 0, a.byPriority.values.fold(1, (m, v) => v > m ? v : m), key: Key('prio-$p')),
                    SectionHeading(tr('analytics.workload')),
                    if (a.workload.isEmpty) Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4), child: Text(tr('analytics.noWorkload'), style: TextStyle(color: c.fgMuted))),
                    for (final (i, w) in a.workload.indexed) _bar(w.name.isEmpty ? '—' : w.name, w.n, a.workload.fold(1, (m, v) => v.n > m ? v.n : m), key: Key('load-$i')),
                    SectionHeading(tr('analytics.ideasFunnel')),
                    if (a.ideas == 0) Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4), child: Text(tr('analytics.noIdeas'), style: TextStyle(color: c.fgMuted))),
                    if (a.ideas > 0) ...<Widget>[
                      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(tr('analytics.ideasTotal', <String, Object?>{'total': a.ideas}), style: TextStyle(fontSize: 12, color: c.fgMuted))),
                      for (final s in _ideaStatuses) _bar(tr('ideas.status.$s'), a.ideasByStatus[s] ?? 0, a.ideasByStatus.values.fold(1, (m, v) => v > m ? v : m), key: Key('idea-$s')),
                    ],
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: Text('${tr('analytics.statWorkspaces', <String, Object?>{'n': a.workspaces})} · ${tr('analytics.statProjects', <String, Object?>{'n': a.projects})}\n${tr('analytics.formulaNote')}', style: TextStyle(fontSize: 12, color: c.fgMuted)),
                    ),
                  ]),
                ),
    );
  }
}
