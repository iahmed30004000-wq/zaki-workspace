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
import '../../work/ui/work_widgets.dart';
import '../projects_models.dart';
import '../projects_state.dart';
import '../../theme/glass_head.dart';

/// «الأهداف» (F3): the goals the person may see, each with its progress; the slider writes through the site for a goal the person may edit and that is not computed from key
/// results (`fromKeyResults`: the number moves with the work, so there is nothing to set by hand — said on the row).
class GoalsScreen extends ConsumerStatefulWidget {
  const GoalsScreen({super.key});

  @override
  ConsumerState<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends ConsumerState<GoalsScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => ref.read(goalsProvider.notifier).refresh()));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(goalsProvider);
    final a = state.data;
    final shown = a == null ? const <Goal>[] : applyFilter(a.goals, ref.watch(filterProvider(goalsSpec.key)), goalsSpec);
    return Scaffold(
      appBar: GlassHeadBar(head: GlassListHead(backKey: const Key('goals-back'), onBack: () => context.canPop() ? context.pop() : context.go('/me'), title: tr('nav.goals'))),
      body: Column(children: <Widget>[
        if (a != null && a.goals.isNotEmpty) FilterBar<Goal>(spec: goalsSpec, items: a.goals),
        if (state.failure != null && state.failure!.offline && a != null) QuietBar(state.failure!.message),
        Expanded(
          child: state.closed
              ? CenterNote(tr('section.view_denied'))
              : a == null
                  ? (state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => ref.read(goalsProvider.notifier).refresh()) : const LoadingNote())
                  : RefreshIndicator(
                      onRefresh: () => ref.read(goalsProvider.notifier).refresh(),
                      child: a.goals.isEmpty
                          ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[SizedBox(height: 320, child: CenterNote(tr('goal.none')))])
                          : shown.isEmpty
                              ? const FilterNoResult(filterKey: 'goals')
                              : ListView(key: const Key('goals-list'), physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[for (final g in shown) _GoalTile(goal: g)]),
                    ),
        ),
      ]),
    );
  }
}

class _GoalTile extends ConsumerStatefulWidget {
  const _GoalTile({required this.goal});
  final Goal goal;

  @override
  ConsumerState<_GoalTile> createState() => _GoalTileState();
}

class _GoalTileState extends ConsumerState<_GoalTile> {
  double? _dragging;

  Future<void> _save(double v) async {
    final failure = await ref.read(goalsProvider.notifier).setProgress(widget.goal.id, v.round());
    if (!mounted) return;
    setState(() => _dragging = null);
    if (failure != null) toastFailure(context, failure);
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    final g = widget.goal;
    final value = (_dragging ?? g.progress).clamp(0, 100).toDouble();
    final editable = g.canEdit && !g.fromKeyResults;
    return Container(
      key: Key('goal-${g.id}'),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.border, width: 0.5))),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        Row(children: <Widget>[
          Expanded(child: Text(g.title, style: TextStyle(fontSize: 15, color: c.fg))),
          Text(tr(g.period == 'MONTHLY' ? 'goal.monthly' : g.period == 'QUARTERLY' ? 'okr.quarterly' : 'goal.weekly'), style: TextStyle(fontSize: 12, color: c.fgMuted)),
        ]),
        if (g.ownerName != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(tr('okr.ownerLine', <String, Object?>{'name': g.ownerName}), style: TextStyle(fontSize: 12, color: c.fgMuted))),
        const SizedBox(height: 6),
        if (editable)
          Slider(key: Key('goal-slider-${g.id}'), value: value, min: 0, max: 100, divisions: 20, label: '${value.round()}%', onChanged: (v) => setState(() => _dragging = v), onChangeEnd: _save)
        else
          LinearProgressIndicator(value: value / 100, minHeight: 4, backgroundColor: c.surface2, color: value >= 100 ? c.ok : c.accent),
        Text(value >= 100 ? tr('goal.achieved') : '${tr('goal.progress')} ${value.round()}%', key: Key('goal-progress-${g.id}'), style: TextStyle(fontSize: 12, color: value >= 100 ? c.ok : c.fgMuted)),
        for (final k in g.keyResults) Padding(padding: const EdgeInsets.only(top: 2), child: Text('${k.title} · ${k.percent.round()}%', style: TextStyle(fontSize: 12, color: c.fgMuted))),
      ]),
    );
  }
}
