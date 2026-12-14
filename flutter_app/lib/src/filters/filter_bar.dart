import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../i18n/dates.dart';
import '../i18n/i18n.dart';
import '../theme/glass.dart' show CountBadge, PillIcon;
import '../theme/zk_theme.dart';
import '../work/ui/work_widgets.dart';
import 'filter_state.dart';
import 'list_filter.dart';
import '../theme/sheets.dart';

/// The strip on top of a list: a search box, a «فلتر» button with the number of choices on it, and — while a choice hides things — a line that says so with the way out (⚠️ / 🔧).
class FilterBar<T> extends ConsumerStatefulWidget {
  const FilterBar({super.key, required this.spec, required this.items, this.search = true});

  /// false: no search box here (the list has its own); only the button and the «filter is on» line.
  final bool search;

  final FilterSpec<T> spec;

  /// Everything the list holds before filtering: the sheet offers only the people and spaces that are really in it.
  final List<T> items;

  @override
  ConsumerState<FilterBar<T>> createState() => _FilterBarState<T>();
}

class _FilterBarState<T> extends ConsumerState<FilterBar<T>> {
  final TextEditingController _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _open() => showFilterSheet<T>(context, widget.spec, widget.items);

  bool get _canFilterBeyondText => canFilterBeyondText(widget.spec);

  @override
  Widget build(BuildContext context) {
    final key = widget.spec.key;
    final f = ref.watch(filterProvider(key));
    ref.listen<ListFilter>(filterProvider(key), (_, next) {
      if (_text.text != next.query) _text.text = next.query;
    });
    if (_text.text.isEmpty && f.query.isNotEmpty) _text.text = f.query;
    final ctl = ref.read(filterProvider(key).notifier);
    return Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        child: Row(children: <Widget>[
          if (!widget.search) const Spacer(),
          if (widget.search)
            Expanded(
              child: TextField(
              key: Key('filter-search-$key'),
              controller: _text,
              textInputAction: TextInputAction.search,
              onChanged: (v) => ctl.set(f.copyWith(query: v)),
              decoration: InputDecoration(
                isDense: true,
                hintText: tr('appshell.filter.search'),
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: f.query.isEmpty ? null : IconButton(key: Key('filter-search-clear-$key'), icon: const Icon(Icons.close, size: 18), onPressed: () => ctl.set(f.copyWith(query: ''))),
              ),
              ),
            ),
          if (widget.search) const SizedBox(width: 8),
          if (_canFilterBeyondText)
          Badge(
            isLabelVisible: f.count > 0,
            label: Text('${f.count}', key: Key('filter-count-$key')),
            child: IconButton.filledTonal(key: Key('filter-button-$key'), tooltip: tr('appshell.filter.button'), icon: const Icon(Icons.tune), onPressed: _open),
          ),
        ]),
      ),
      if (f.hidesMore) FilterOnNote(filterKey: key),
    ]);
  }
}

/// The sheet of a list's filter: its states, people, space and dates, offering only what the list really holds. It opens over the whole app (the root
/// navigator): from one of the four places under the bar, a sheet on their own navigator was measured against the bar it hid, and kept its room as
/// an empty band at its foot (the review of step 7a).
Future<void> showFilterSheet<T>(BuildContext context, FilterSpec<T> spec, List<T> items) => showZkSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FilterSheet<T>(spec: spec, items: items),
    );

/// Does this list filter by more than its words (and so has a «فلتر» button)?
bool canFilterBeyondText<T>(FilterSpec<T> spec) => spec.stateOptions.isNotEmpty || spec.people != null || spec.space != null || spec.date != null;

/// ⚠️ The line that says a choice of the filter hides things, with the way out 🔧 (the button that clears it).
class FilterOnNote extends ConsumerWidget {
  const FilterOnNote({super.key, required this.filterKey});
  final String filterKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final f = ref.watch(filterProvider(filterKey));
    final ctl = ref.read(filterProvider(filterKey).notifier);
    return Container(
      key: Key('filter-on-$filterKey'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        Expanded(
          child: Text('${tr('appshell.filter.on', <String, Object?>{'count': f.count})}\n${tr('appshell.filter.on_hint')} ${tr('appshell.filter.on_fix')}', style: TextStyle(fontSize: 12, color: c.fgMuted, height: 1.4)),
        ),
        TextButton(key: Key('filter-clear-$filterKey'), onPressed: ctl.clearChoices, child: Text(tr('appshell.filter.clear'))),
      ]),
    );
  }
}

/// The «فلتر» button alone, as an icon of a glass pill (the chat list's head): the same sheet as [FilterBar]'s, the number of choices on its corner,
/// the accent while a choice is on.
class FilterPillButton<T> extends ConsumerWidget {
  const FilterPillButton({super.key, required this.spec, required this.items});
  final FilterSpec<T> spec;
  final List<T> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final f = ref.watch(filterProvider(spec.key));
    return Stack(clipBehavior: Clip.none, children: <Widget>[
      PillIcon(key: Key('filter-button-${spec.key}'), icon: Icons.tune_rounded, label: tr('appshell.filter.button'), color: f.count > 0 ? c.accent : null, onPressed: () => showFilterSheet<T>(context, spec, items)),
      if (f.count > 0) PositionedDirectional(top: -2, end: -2, child: CountBadge(key: Key('filter-count-${spec.key}'), count: f.count)),
    ]);
  }
}

/// What a list shows when the filter leaves nothing: says so, and clears it.
class FilterNoResult extends ConsumerWidget {
  const FilterNoResult({super.key, required this.filterKey});
  final String filterKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[
      SizedBox(
        height: 300,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: <Widget>[
          Flexible(child: CenterNote(tr('appshell.filter.none'), hint: tr('appshell.filter.none_hint'))),
          if (ref.watch(filterProvider(filterKey)).active) TextButton(key: Key('filter-none-clear-$filterKey'), onPressed: ref.read(filterProvider(filterKey).notifier).clear, child: Text(tr('appshell.filter.clear'))),
        ]),
      ),
    ]);
  }
}

class _FilterSheet<T> extends ConsumerWidget {
  const _FilterSheet({required this.spec, required this.items});
  final FilterSpec<T> spec;
  final List<T> items;

  Set<String> _toggle(Set<String> set, String id) => set.contains(id) ? (Set<String>.of(set)..remove(id)) : (Set<String>.of(set)..add(id));

  Widget _group(BuildContext context, String title, List<FilterOption> options, Set<String> chosen, String keyPart, void Function(String) onTap) {
    if (options.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(title, style: const TextStyle(fontWeight: FontWeight.w600))),
        Wrap(spacing: 8, runSpacing: 4, children: <Widget>[
          for (final o in options) FilterChip(key: Key('filter-$keyPart-${o.id}'), label: Text(o.label), selected: chosen.contains(o.id), onSelected: (_) => onTap(o.id)),
        ]),
      ]),
    );
  }

  Future<void> _pick(BuildContext context, WidgetRef ref, ListFilter f) async {
    final now = DateTime.now();
    final r = await showDateRangePicker(context: context, firstDate: DateTime(now.year - 5), lastDate: DateTime(now.year + 2), initialDateRange: f.from != null && f.to != null ? DateTimeRange(start: f.from!, end: f.to!) : null, builder: keepPickerSize);
    if (r != null) ref.read(filterProvider(spec.key).notifier).set(f.withDates(from: r.start, to: r.end));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = ref.watch(filterProvider(spec.key));
    final ctl = ref.read(filterProvider(spec.key).notifier);
    final people = peopleIn(items, spec);
    final spaces = spacesIn(items, spec);
    final custom = f.preset == null && (f.from != null || f.to != null);
    final presets = <(String, String)>[('today', 'appshell.filter.date_today'), ('week', 'appshell.filter.date_week'), ('month', 'appshell.filter.date_month')];
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: SingleChildScrollView(
          key: const Key('filter-sheet'),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Text(tr('appshell.filter.title'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            _group(context, tr(spec.stateLabelKey), spec.stateOptions, f.states, 'state', (id) => ctl.set(f.copyWith(states: _toggle(f.states, id)))),
            _group(context, tr(spec.peopleLabelKey), people, f.people, 'person', (id) => ctl.set(f.copyWith(people: _toggle(f.people, id)))),
            _group(context, tr(spec.spaceLabelKey), spaces, f.spaces, 'space', (id) => ctl.set(f.copyWith(spaces: _toggle(f.spaces, id)))),
            if (spec.date != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                  Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(tr('appshell.filter.date'), style: const TextStyle(fontWeight: FontWeight.w600))),
                  Wrap(spacing: 8, runSpacing: 4, children: <Widget>[
                    for (final p in presets) ChoiceChip(key: Key('filter-date-${p.$1}'), label: Text(tr(p.$2)), selected: f.preset == p.$1, onSelected: (on) => ctl.set(f.withDates(preset: on ? p.$1 : null))),
                    ChoiceChip(
                      key: const Key('filter-date-pick'),
                      label: Text(custom ? tr('appshell.filter.date_range', <String, Object?>{'from': f.from == null ? '…' : fmtShort(f.from!), 'to': f.to == null ? '…' : fmtShort(f.to!)}) : tr('appshell.filter.date_pick')),
                      selected: custom,
                      onSelected: (_) => unawaited(_pick(context, ref, f)),
                    ),
                  ]),
                ]),
              ),
            Row(children: <Widget>[
              TextButton(key: const Key('filter-sheet-clear'), onPressed: f.hidesMore ? ctl.clearChoices : null, child: Text(tr('appshell.filter.clear'))),
              const Spacer(),
              FilledButton(key: const Key('filter-sheet-done'), onPressed: () => Navigator.of(context).pop(), child: Text(tr('appshell.filter.done'))),
            ]),
          ]),
        ),
      ),
    );
  }
}
