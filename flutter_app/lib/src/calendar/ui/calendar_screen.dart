import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../projects/ui/projects_widgets.dart';
import '../../theme/palettes.g.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/work_widgets.dart';
import '../calendar_logic.dart';
import '../calendar_models.dart';
import '../calendar_state.dart';
import '../../theme/glass_head.dart';

/// «التقويم» (F6b): the month's grid, Sunday first, a dot under every day that has a task due; a tap on a day lists its tasks and a tap on a task opens it. «مهامي فقط» narrows it.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  String? _picked;

  CalendarController get _ctl => ref.read(calendarProvider.notifier);

  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => _ctl.open()));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(calendarProvider);
    final c = ref.zk;
    final a = state.data;
    final month = state.month ?? a?.month;
    final tasks = a == null ? const <String, List<CalendarTask>>{} : CalendarLogic.byDay(a.tasks, zone: a.timeZone);
    final selected = _picked ?? ((a != null && a.month == month && a.todayIso.startsWith('$month')) ? a.todayIso : null);
    return Scaffold(
      appBar: GlassHeadBar(head: GlassListHead(backKey: const Key('calendar-back'), onBack: () => context.canPop() ? context.pop() : context.go('/me'), title: tr('cal.title'))),
      body: state.closed
          ? CenterNote(tr('section.view_denied'))
          : month == null || a == null
              ? (state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => _ctl.refresh()) : const LoadingNote())
              : Column(children: <Widget>[
                  if (state.failure != null && state.failure!.offline) QuietBar(state.failure!.message),
                  Row(children: <Widget>[
                    IconButton(key: const Key('calendar-next'), tooltip: tr('cal.next'), icon: const Icon(Icons.chevron_right), onPressed: () => _go(CalendarLogic.shift(month, 1))),
                    Expanded(child: Text('${tr('format.month.${int.parse(month.split('-')[1]) - 1}')} ${month.split('-').first}', key: const Key('calendar-month'), textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: c.fg))),
                    IconButton(key: const Key('calendar-prev'), tooltip: tr('cal.prev'), icon: const Icon(Icons.chevron_left), onPressed: () => _go(CalendarLogic.shift(month, -1))),
                  ]),
                  SwitchListTile(key: const Key('calendar-mine'), dense: true, title: Text(tr('cal.mineOnly')), value: state.mine, onChanged: (v) => unawaited(_ctl.open(mine: v))),
                  Row(children: <Widget>[for (var i = 0; i < 7; i++) Expanded(child: Center(child: Text(tr('format.weekday_short.$i'), style: TextStyle(fontSize: 11, color: c.fgMuted))))]),
                  _grid(month, tasks, selected, c, a.todayIso),
                  const Divider(height: 1),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () => _ctl.refresh(),
                      child: _dayList(tasks, selected, a.tasks.isEmpty),
                    ),
                  ),
                ]),
    );
  }

  void _go(String month) {
    setState(() => _picked = null);
    unawaited(_ctl.open(month: month));
  }

  Widget _grid(String month, Map<String, List<CalendarTask>> tasks, String? selected, ZkColors c, String today) {
    final cells = CalendarLogic.cells(month);
    return Column(children: <Widget>[
      for (var row = 0; row < cells.length ~/ 7; row++)
        Row(children: <Widget>[
          for (var col = 0; col < 7; col++)
            Expanded(
              child: () {
                final day = cells[row * 7 + col];
                if (day == null) return const SizedBox(height: 44);
                final key = CalendarLogic.dayKey(month, day);
                final n = tasks[key]?.length ?? 0;
                final isSel = key == selected;
                return InkWell(
                  key: Key('day-$key'),
                  onTap: () => setState(() => _picked = key),
                  child: Container(
                    height: 44,
                    margin: const EdgeInsets.all(1),
                    decoration: BoxDecoration(color: isSel ? c.accent.withValues(alpha: 0.15) : null, borderRadius: BorderRadius.circular(8), border: key == today ? Border.all(color: c.accent, width: 1) : null),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: <Widget>[
                      Text('$day', style: TextStyle(fontSize: 14, color: c.fg)),
                      if (n > 0) Text('$n', key: Key('day-count-$key'), style: TextStyle(fontSize: 10, color: c.accent)),
                    ]),
                  ),
                );
              }(),
            ),
        ]),
    ]);
  }

  Widget _dayList(Map<String, List<CalendarTask>> tasks, String? selected, bool monthEmpty) {
    final list = selected == null ? const <CalendarTask>[] : (tasks[selected] ?? const <CalendarTask>[]);
    if (list.isEmpty) {
      return ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[SizedBox(height: 200, child: CenterNote(monthEmpty ? tr('cal.empty') : tr('prod.noSchedule')))]);
    }
    return ListView(key: const Key('calendar-day-list'), physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[
      for (final t in list) ListRow(key: Key('cal-task-${t.id}'), title: t.title, sub: t.key, onTap: () => context.push('/task/${t.id}')),
    ]);
  }
}
