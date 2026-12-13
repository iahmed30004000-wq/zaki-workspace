import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../filters/filter_bar.dart';
import '../../filters/filter_state.dart';
import '../../filters/list_filter.dart';
import '../../filters/list_specs.dart';
import '../../i18n/i18n.dart';
import '../../theme/glass.dart';
import '../../theme/glass_tabs.dart';
import '../../theme/palettes.g.dart';
import '../../theme/size_reporter.dart';
import '../../theme/zk_theme.dart';
import '../work_models.dart';
import '../work_state.dart';
import '../work_text.dart';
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

class _MyWorkScreenState extends ConsumerState<MyWorkScreen> {
  final TextEditingController _search = TextEditingController();

  /// The search field is open (it opens by itself when the filter kept words from the last visit: the words that hide rows are always on screen).
  bool _searching = false;

  /// The height of what floats over the rows (the tabs and the notes under them): the rows start under it and scroll beneath it.
  double _floatSpace = 0;

  @override
  void initState() {
    super.initState();
    final kept = ref.read(filterProvider(tasksSpec.key)).query;
    if (kept.isNotEmpty) {
      _searching = true;
      _search.text = kept;
    }
    unawaited(Future<void>.microtask(() => ref.read(myWorkProvider.notifier).refresh()));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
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

  void _query(String words) {
    final ctl = ref.read(filterProvider(tasksSpec.key).notifier);
    ctl.set(ref.read(filterProvider(tasksSpec.key)).copyWith(query: words));
  }

  void _closeSearch() {
    _search.clear();
    _query('');
    setState(() => _searching = false);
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
    ref.listen<ListFilter>(filterProvider(tasksSpec.key), (_, next) {
      if (_search.text != next.query) _search.text = next.query;
      if (next.query.isNotEmpty && !_searching) setState(() => _searching = true);
    });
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
          Padding(padding: const EdgeInsets.fromLTRB(8, 6, 8, 0), child: _searching ? _searchPill(c) : _titleRow(c, items: all, canFilter: answer != null && canFilterBeyondText(tasksSpec))),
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
      meta: <String>[t.projectName, if (t.assigneeNames.isNotEmpty) t.assigneeNames.join(' · ')].where((s) => s.isNotEmpty).join(' · '),
      due: due,
      pinned: t.pinned,
      private: t.private,
      canTick: row.editable,
      onTick: () => _tick(t.id, !t.done),
      onTap: () => _open(t.id),
    );
  }

  /// The title at the start; the filter and the search in one pill at the end (the chat list's head).
  Widget _titleRow(ZkColors c, {required List<WorkRow> items, required bool canFilter}) => Row(children: <Widget>[
        const SizedBox(width: 8),
        Expanded(child: Text(tr('mywork.title'), key: const Key('mywork-title'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 26, height: 1.2, fontWeight: FontWeight.w700, color: c.fg))),
        GlassPill(content: GlassContent.icons, children: <Widget>[
          if (canFilter) FilterPillButton<WorkRow>(spec: tasksSpec, items: items),
          PillIcon(key: const Key('mywork-search-toggle'), icon: Icons.search_rounded, label: tr('appshell.filter.search'), onPressed: () => setState(() => _searching = true)),
        ]),
      ]);

  /// While searching, the title row is the search field, in glass, with the way out at its end (which also clears the words).
  Widget _searchPill(ZkColors c) => Glass(
        key: const Key('mywork-search-pill'),
        radius: GlassSpec.button / 2,
        child: SizedBox(
          height: GlassSpec.button,
          child: Row(children: <Widget>[
            const SizedBox(width: 12),
            Icon(Icons.search_rounded, size: 20, color: c.fgMuted),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                key: Key('filter-search-${tasksSpec.key}'),
                controller: _search,
                autofocus: _search.text.isEmpty,
                textInputAction: TextInputAction.search,
                style: TextStyle(fontSize: 16, color: c.fg),
                decoration: InputDecoration(
                  hintText: tr('appshell.filter.search'),
                  hintStyle: TextStyle(fontSize: 16, color: c.fgMuted),
                  isDense: true,
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
                onChanged: _query,
              ),
            ),
            PillIcon(key: const Key('mywork-search-toggle'), icon: Icons.close_rounded, label: tr('chatui.search.clear'), onPressed: _closeSearch),
          ]),
        ),
      );
}
