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
import '../work_models.dart';
import '../work_state.dart';
import '../work_text.dart';
import 'work_widgets.dart';

/// «مهامي» (F2): the six tabs of the site's page, each with its count; a tick closes or reopens a task through the site's route.
class MyWorkScreen extends ConsumerStatefulWidget {
  const MyWorkScreen({super.key});

  @override
  ConsumerState<MyWorkScreen> createState() => _MyWorkScreenState();
}

class _MyWorkScreenState extends ConsumerState<MyWorkScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => ref.read(myWorkProvider.notifier).refresh()));
  }

  Future<void> _open(String id) async {
    await context.push('/task/$id');
    if (mounted) unawaited(ref.read(myWorkProvider.notifier).refresh());
  }

  Future<void> _tick(String id, bool done) async {
    tickFeedback();
    final failure = await ref.read(myWorkProvider.notifier).toggle(id, done);
    if (failure != null && mounted) toastFailure(context, failure);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(myWorkProvider);
    final c = ref.zk;
    final answer = state.answer;
    final failure = state.failure;
    final loaded = state.loaded.contains(state.tab);
    final filter = ref.watch(filterProvider(tasksSpec.key));
    final all = answer?.rows ?? const <WorkRow>[];
    final shown = applyFilter(all, filter, tasksSpec);
    return Scaffold(
      appBar: AppBar(title: Text(tr('mywork.title'))),
      body: Column(children: <Widget>[
        SizedBox(
          height: 52,
          child: SingleChildScrollView(
            key: const Key('mywork-tabs'),
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(children: <Widget>[
              for (final t in myWorkTabs)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    key: Key('mywork-tab-$t'),
                    label: Text(<String>[tr('mywork.tab.$t'), if ((state.counts[t] ?? 0) > 0) '${state.counts[t]}'].join('  ')),
                    selected: state.tab == t,
                    onSelected: (_) => unawaited(ref.read(myWorkProvider.notifier).show(t)),
                  ),
                ),
            ]),
          ),
        ),
        if (answer != null) FilterBar<WorkRow>(spec: tasksSpec, items: all),
        if (failure != null && failure.offline && answer != null) QuietBar(failure.message),
        Expanded(
          child: state.closed
              ? CenterNote(tr('section.view_denied'))
              : answer == null && !loaded
                  ? CenterNote(tr('chath.loading'))
                  : answer == null
                      ? FailedNote(title: tr('mytasks.error.load'), failure: failure!, onRetry: () => ref.read(myWorkProvider.notifier).refresh())
                      : RefreshIndicator(
                          onRefresh: () => ref.read(myWorkProvider.notifier).refresh(),
                          child: shown.isEmpty && all.isNotEmpty
                              ? const FilterNoResult(filterKey: 'tasks')
                              : shown.isEmpty
                              ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[SizedBox(height: 300, child: CenterNote(tr('mytasks.empty.title'), hint: tr('mywork.empty')))])
                              : ListView.builder(
                                  key: const Key('mywork-rows'),
                                  physics: const AlwaysScrollableScrollPhysics(),
                                  itemCount: shown.length,
                                  itemBuilder: (context, i) {
                                    final row = shown[i];
                                    final t = row.task;
                                    final due = t.done ? null : dueChipOf(t.dueDate);
                                    return TaskTile(
                                      key: ValueKey<String>('mywork-${t.id}'),
                                      tickKey: Key('tick-${t.id}'),
                                      title: t.title,
                                      done: t.done,
                                      priority: t.priority,
                                      meta: <String>[t.projectName, if (t.assigneeNames.isNotEmpty) t.assigneeNames.join(' · ')].where((s) => s.isNotEmpty).join(' · '),
                                      due: due,
                                      pinned: t.pinned,
                                      private: t.private,
                                      canTick: row.editable,
                                      onTick: () => _tick(t.id, !t.done),
                                      onTap: () => _open(t.id),
                                    );
                                  },
                                ),
                        ),
        ),
      ]),
      backgroundColor: c.surface,
    );
  }
}
