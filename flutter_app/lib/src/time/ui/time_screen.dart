import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../projects/ui/projects_widgets.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/work_widgets.dart';
import '../time_models.dart';
import '../time_state.dart';
import '../../theme/glass_head.dart';

/// The live number of a running timer, redrawn every second from the server's start and the server's clock (never the phone's date).
class RunningClock extends StatefulWidget {
  const RunningClock({super.key, required this.timer, this.style});
  final RunningTimer timer;
  final TextStyle? style;

  @override
  State<RunningClock> createState() => _RunningClockState();
}

class _RunningClockState extends State<RunningClock> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(formatClock(widget.timer.elapsed(DateTime.now())), key: const Key('time-clock'), style: widget.style, textDirection: TextDirection.ltr);
}

/// «وقتي اليوم» (F6f): the timer that is running, today's total, and the report of the week or the month with its entries.
/// ⚠️ A timer a person forgets is closed by the site after 12 hours and the entry is marked. 🔧 The marked entry is shown with the site's own warning and can be deleted by its owner.
class TimeScreen extends ConsumerStatefulWidget {
  const TimeScreen({super.key});

  @override
  ConsumerState<TimeScreen> createState() => _TimeScreenState();
}

class _TimeScreenState extends ConsumerState<TimeScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() async {
      await ref.read(myTimeProvider.notifier).refresh();
      if (mounted) await ref.read(timeReportProvider.notifier).refresh();
    }));
  }

  Future<void> _stop() async {
    final out = await ref.read(myTimeProvider.notifier).stop();
    if (!mounted) return;
    if (!out.ok) {
      toastFailure(context, out.failure!);
      return;
    }
    toast(context, tr('tt.toast.stopped', <String, Object?>{'hm': formatHm(ref.read(myTimeProvider).data?.todaySeconds ?? 0)}));
    unawaited(ref.read(timeReportProvider.notifier).refresh());
  }

  Future<void> _delete(ReportRow row) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(tr('tt.confirm_delete')),
        actions: <Widget>[
          TextButton(key: const Key('confirm-cancel'), onPressed: () => Navigator.of(context).pop(false), child: Text(tr('tt.cancel'))),
          FilledButton(key: const Key('confirm-ok'), onPressed: () => Navigator.of(context).pop(true), child: Text(tr('tt.delete'))),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final out = await ref.read(timeReportProvider.notifier).delete(row.id);
    if (!mounted) return;
    toast(context, out.ok ? tr('tt.toast.deleted') : out.failure!.message);
  }

  @override
  Widget build(BuildContext context) {
    final mine = ref.watch(myTimeProvider);
    final report = ref.watch(timeReportProvider);
    final month = ref.read(timeReportProvider.notifier).month;
    final c = ref.zk;
    final my = mine.data;
    final timer = my?.timer;
    final rep = report.data;
    return Scaffold(
      appBar: GlassHeadBar(head: GlassListHead(backKey: const Key('time-back'), onBack: () => context.canPop() ? context.pop() : context.go('/me'), title: tr('tt.today.title'))),
      body: mine.closed
          ? CenterNote(tr('section.view_denied'))
          : my == null
              ? (mine.loaded && mine.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: mine.failure!, onRetry: () => ref.read(myTimeProvider.notifier).refresh()) : const LoadingNote())
              : RefreshIndicator(
                  onRefresh: () async {
                    await ref.read(myTimeProvider.notifier).refresh();
                    await ref.read(timeReportProvider.notifier).refresh();
                  },
                  child: ListView(key: const Key('time-body'), physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 24), children: <Widget>[
                    if (mine.failure != null && mine.failure!.offline) QuietBar(mine.failure!.message),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: timer == null
                          ? Text(tr('tt.today.none'), key: const Key('time-none'), style: TextStyle(fontSize: 15, color: c.fgMuted))
                          : Row(children: <Widget>[
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                                  Text(tr('tt.today.running_on'), style: TextStyle(fontSize: 12, color: c.fgMuted)),
                                  Text(timer.entry.taskTitle, key: const Key('time-running-task'), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: c.fg)),
                                  RunningClock(timer: timer, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: c.accent)),
                                ]),
                              ),
                              FilledButton(key: const Key('time-stop'), onPressed: _stop, child: Text(tr('tt.stop'))),
                            ]),
                    ),
                    Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: Text(tr('tt.today.total_aria', <String, Object?>{'hm': formatHm(my.todaySeconds)}), key: const Key('time-today'), style: TextStyle(fontSize: 14, color: c.fg))),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                      child: Row(children: <Widget>[
                        ChoiceChip(key: const Key('time-week'), label: Text(tr('tt.report.week')), selected: !month, onSelected: (_) => unawaited(ref.read(timeReportProvider.notifier).show(month: false))),
                        const SizedBox(width: 8),
                        ChoiceChip(key: const Key('time-month'), label: Text(tr('tt.report.month')), selected: month, onSelected: (_) => unawaited(ref.read(timeReportProvider.notifier).show(month: true))),
                      ]),
                    ),
                    if (rep == null)
                      Padding(padding: const EdgeInsets.all(24), child: report.loaded && report.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: report.failure!, onRetry: () => ref.read(timeReportProvider.notifier).refresh()) : const LoadingNote())
                    else ...<Widget>[
                      SectionHeading(tr('tt.report.total')),
                      Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 4), child: Text('${formatHm(rep.totalSeconds)}   ${rep.from} → ${rep.to}', key: const Key('time-total'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: c.fg))),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                          Text('⚠️ ${tr('tt.report.warn')}', style: TextStyle(fontSize: 12, color: c.fgMuted)),
                          Text('🔧 ${tr('tt.report.fix')}', style: TextStyle(fontSize: 12, color: c.fgMuted)),
                        ]),
                      ),
                      if (rep.byDay.isNotEmpty) ...<Widget>[
                        SectionHeading(tr('tt.report.by_day')),
                        for (final g in rep.byDay) ListRow(key: Key('time-day-${g.key}'), title: g.label.isEmpty ? g.key : g.label, trailing: Text(formatHm(g.seconds), style: TextStyle(fontSize: 14, color: c.fg))),
                      ],
                      if (rep.byProject.isNotEmpty) ...<Widget>[
                        SectionHeading(tr('tt.report.by_project')),
                        for (final g in rep.byProject) ListRow(key: Key('time-project-${g.key}'), title: g.label.isEmpty ? tr('tt.report.no_project') : g.label, trailing: Text(formatHm(g.seconds), style: TextStyle(fontSize: 14, color: c.fg))),
                      ],
                      SectionHeading(tr('tt.report.entries'), count: rep.rows.length),
                      if (rep.rows.isEmpty) Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 8), child: Text(tr('tt.report.empty'), key: const Key('time-empty'), style: TextStyle(fontSize: 13, color: c.fgMuted))),
                      for (final r in rep.rows)
                        ListRow(
                          key: Key('time-row-${r.id}'),
                          title: r.taskTitle,
                          sub: <String>[r.day, if (r.projectName != null) r.projectName!, if (r.note.isNotEmpty) r.note, if (r.autoStopped) tr('tt.auto_stopped')].join(' · '),
                          trailing: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
                            Text(formatHm(r.seconds), style: TextStyle(fontSize: 14, color: r.autoStopped ? c.warn : c.fg)),
                            IconButton(key: Key('time-delete-${r.id}'), tooltip: tr('tt.delete'), icon: Icon(Icons.delete_outline, size: 20, color: c.fgMuted), onPressed: () => _delete(r)),
                          ]),
                        ),
                    ],
                  ]),
                ),
    );
  }
}

/// The small card on a task: «ابدأ» or «وقّف», the clock of the running timer and the task's total. It is not there when the company switched the feature off or the person cannot track (the site says so with a 404).
class TaskTimeBox extends ConsumerStatefulWidget {
  const TaskTimeBox({super.key, required this.taskId});
  final String taskId;

  @override
  ConsumerState<TaskTimeBox> createState() => _TaskTimeBoxState();
}

class _TaskTimeBoxState extends ConsumerState<TaskTimeBox> {
  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => ref.read(taskTimeProvider(widget.taskId).notifier).refresh()));
  }

  Future<void> _start() async {
    final r = await ref.read(taskTimeProvider(widget.taskId).notifier).start();
    if (!mounted) return;
    if (!r.out.ok) {
      toastFailure(context, r.out.failure!);
    } else if (r.stopped != null) {
      toast(context, tr('tt.toast.stopped_other', <String, Object?>{'title': r.stopped!.taskTitle, 'hm': formatHm(r.stopped!.seconds)}));
    } else {
      toast(context, tr('tt.toast.started'));
    }
  }

  Future<void> _stop() async {
    final out = await ref.read(taskTimeProvider(widget.taskId).notifier).stop();
    if (!mounted) return;
    if (!out.ok) toastFailure(context, out.failure!);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(taskTimeProvider(widget.taskId));
    final t = state.data;
    if (state.closed || t == null || !t.canTrack) return const SizedBox.shrink();
    final c = ref.zk;
    final here = t.runningOn(widget.taskId);
    final elsewhere = t.running != null && !here;
    return Container(
      key: const Key('task-time'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        Row(children: <Widget>[
          Expanded(
            child: here
                ? Row(children: <Widget>[
                    Text('${tr('tt.running')}  ', style: TextStyle(fontSize: 13, color: c.fgMuted)),
                    RunningClock(timer: t.timer!, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: c.accent)),
                  ])
                : Text('${tr('tt.total')}: ${formatHm(t.totalSeconds)}', key: const Key('task-time-total'), style: TextStyle(fontSize: 14, color: c.fg)),
          ),
          if (here) FilledButton(key: const Key('task-time-stop'), onPressed: _stop, child: Text(tr('tt.stop'))) else OutlinedButton(key: const Key('task-time-start'), onPressed: _start, child: Text(tr('tt.start'))),
        ]),
        if (elsewhere) Padding(padding: const EdgeInsets.only(top: 4), child: Text(tr('tt.running_elsewhere', <String, Object?>{'title': t.running!.taskTitle}), key: const Key('task-time-elsewhere'), style: TextStyle(fontSize: 12, color: c.fgMuted))),
      ]),
    );
  }
}
