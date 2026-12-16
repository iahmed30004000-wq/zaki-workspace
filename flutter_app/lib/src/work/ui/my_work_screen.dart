import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../filters/filter_bar.dart';
import '../../filters/filter_state.dart';
import '../../filters/glass_search.dart';
import '../../filters/list_filter.dart';
import '../../filters/list_specs.dart';
import '../../i18n/i18n.dart';
import '../../theme/glass.dart';
import '../../theme/glass_head.dart';
import '../../theme/glass_tabs.dart';
import '../../theme/size_reporter.dart';
import '../../theme/zk_theme.dart';
import '../work_models.dart';
import '../work_state.dart';
import '../work_text.dart';
import 'instant_work.dart';
import 'work_widgets.dart';

/// «مهامي» (F2): the six tabs of the site's page, each with its count; a tick closes or reopens a task through the site's route.
///
/// The head is the chat list's: the title at the start with the filter and the search in ONE glass pill at the end (the search opens as a glass
/// field in the title's place), and under it the six tabs in one glass strip (Kotlin's `PillStrip`). The rows scroll under the strip, frosted, and
/// stop under the title: nothing passes behind words that are not on glass.
class MyWorkScreen extends ConsumerStatefulWidget {
  const MyWorkScreen({super.key});

  @override
  ConsumerState<MyWorkScreen> createState() => _MyWorkScreenState();
}

class _MyWorkScreenState extends ConsumerState<MyWorkScreen> with GlassListSearch<MyWorkScreen> {
  @override
  String get searchFilterKey => tasksSpec.key;

  /// The height of what floats over the rows (the tabs and the notes under them): the rows start under it and scroll beneath it.
  double _floatSpace = 0;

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
    // the words can be cleared from elsewhere («امسح الفلتر» of an empty answer): the field shows what the filter holds. Words that arrive after the
    // screen opened — the kept filter is read from the phone once the app starts — open the field: words that hide rows are always on screen
    followSearchWords();
    final all = answer?.rows ?? const <WorkRow>[];
    final shown = applyFilter(all, filter, tasksSpec);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final pad = EdgeInsets.only(top: _floatSpace, bottom: bottom + 24);
    final notes = <Widget>[
      if (filter.hidesMore) FilterOnNote(filterKey: tasksSpec.key),
      if (failure != null && failure.offline && answer != null) QuietBar(failure.message),
    ];
    return Scaffold(
      backgroundColor: c.surface,
      body: SafeArea(
        bottom: false,
        child: Column(children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
            // the title at the start; the filter and the search in one pill at the end (the chat list's head). While searching, the field
            // takes the line, with the way out at its end (which also clears the words)
            child: GlassListHead(
              titleKey: const Key('mywork-title'),
              title: tr('mywork.title'),
              pill: <Widget>[
                if (answer != null && canFilterBeyondText(tasksSpec)) FilterPillButton<WorkRow>(spec: tasksSpec, items: all),
                PillIcon(key: const Key('mywork-search-toggle'), icon: Icons.search_rounded, label: tr('appshell.filter.search'), onPressed: openSearch),
              ],
              search: searching ? searchPill(pillKey: const Key('mywork-search-pill'), closeKey: const Key('mywork-search-toggle')) : null,
            ),
          ),
          Expanded(
            child: Stack(children: <Widget>[
              Positioned.fill(
                child: state.closed
                    ? CenterNote(tr('section.view_denied'))
                    : answer == null && !loaded
                        ? const LoadingNote()
                        : answer == null
                            ? FailedNote(title: tr('mytasks.error.load'), failure: failure!, onRetry: () => ref.read(myWorkProvider.notifier).refresh())
                            : RefreshIndicator(
                                edgeOffset: _floatSpace,
                                onRefresh: () => ref.read(myWorkProvider.notifier).refresh(),
                                child: shown.isEmpty && all.isNotEmpty
                                    ? Padding(padding: EdgeInsets.only(top: _floatSpace), child: const FilterNoResult(filterKey: 'tasks'))
                                    : shown.isEmpty
                                        ? ListView(physics: const AlwaysScrollableScrollPhysics(), padding: pad, children: <Widget>[SizedBox(height: 300, child: CenterNote(tr('mytasks.empty.title'), hint: tr('mywork.empty')))])
                                        : ListView.builder(
                                            key: const Key('mywork-rows'),
                                            physics: const AlwaysScrollableScrollPhysics(),
                                            padding: pad,
                                            itemCount: shown.length,
                                            itemBuilder: (context, i) => _row(shown[i]),
                                          ),
                              ),
              ),
              // the tabs float in glass over the rows (the chat list's folders); a note keeps its own solid surface under them
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SizeReporter(
                  onSize: (size) {
                    if ((size.height - _floatSpace).abs() > 0.5 && mounted) setState(() => _floatSpace = size.height);
                  },
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
                      // «+ مهمة فورية» as the site's «مهامي» has it: drawn only while the site offers it to this person
                      Align(alignment: AlignmentDirectional.centerStart, child: Padding(padding: const EdgeInsets.only(bottom: 6), child: InstantTaskButton(onSent: () => unawaited(ref.read(myWorkProvider.notifier).refresh())))),
                      GlassTabStrip(
                        key: const Key('mywork-tabs'),
                        children: <Widget>[
                          for (final t in myWorkTabs)
                            GlassTab(
                              key: Key('mywork-tab-$t'),
                              label: tr('mywork.tab.$t'),
                              count: state.counts[t] ?? 0,
                              selected: state.tab == t,
                              onTap: () => unawaited(ref.read(myWorkProvider.notifier).show(t)),
                            ),
                        ],
                      ),
                      for (final n in notes)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Material(color: c.surface2, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), clipBehavior: Clip.antiAlias, child: n),
                        ),
                    ]),
                  ),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _row(WorkRow row) {
    final t = row.task;
    final due = t.done ? null : dueChipOf(t.dueDate);
    return TaskTile(
      key: ValueKey<String>('mywork-${t.id}'),
      tickKey: Key('tick-${t.id}'),
      title: t.title,
      done: t.done,
      priority: t.priority,
      summary: row.summary,
      meta: <String>[t.projectName, if (t.assigneeNames.isNotEmpty) t.assigneeNames.join(' · ')].where((s) => s.isNotEmpty).join(' · '),
      due: due,
      pinned: t.pinned,
      private: t.private,
      canTick: row.editable,
      onTick: () => _tick(t.id, !t.done),
      onTap: () => _open(t.id),
    );
  }
}
