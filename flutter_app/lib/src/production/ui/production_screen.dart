import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/dates.dart';
import '../../i18n/i18n.dart';
import '../../projects/ui/projects_widgets.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/work_widgets.dart';
import '../production_state.dart';
import '../../theme/glass_head.dart';

/// «الروتين اليومي» (F6n): the day's recurring jobs with who they are for; a tick marks one done (the site checks the person again), and the arrows go to the day before or after.
/// A person without the section gets the site's «not here» note; an external partner is refused by the site and sees the same.
class ProductionScreen extends ConsumerStatefulWidget {
  const ProductionScreen({super.key});

  @override
  ConsumerState<ProductionScreen> createState() => _ProductionScreenState();
}

class _ProductionScreenState extends ConsumerState<ProductionScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => ref.read(productionProvider.notifier).open()));
  }

  Future<void> _tick(RoutineItem i) async {
    final out = await ref.read(productionProvider.notifier).tick(i, !i.done);
    if (!mounted) return;
    if (out.failure != null) toastFailure(context, out.failure!);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(productionProvider);
    final c = ref.zk;
    final list = state.data;
    final parsed = list == null ? null : DateTime.tryParse(list.day);
    return Scaffold(
      appBar: GlassHeadBar(head: GlassListHead(backKey: const Key('production-back'), onBack: () => context.canPop() ? context.pop() : context.go('/me'), title: tr('prod.title'))),
      body: state.closed
          ? CenterNote(tr('section.view_denied'))
          : list == null
              ? (state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => ref.read(productionProvider.notifier).open()) : const LoadingNote())
              : Column(children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(children: <Widget>[
                      IconButton(key: const Key('production-prev'), tooltip: tr('prod.prevDay'), icon: const Icon(Icons.chevron_right), onPressed: () => ref.read(productionProvider.notifier).shift(-1)),
                      Expanded(
                        child: Column(children: <Widget>[
                          Text(parsed == null ? list.day : '${tr('format.weekday_long.${parsed.weekday % 7}')} ${fmtShort(parsed)}', key: const Key('production-day'), style: TextStyle(fontWeight: FontWeight.w600, color: c.fg)),
                          Text(list.items.isEmpty ? tr('prod.noSchedule') : '${list.doneCount}/${list.items.length} ${tr('prod.doneRatio')}', key: const Key('production-ratio'), style: TextStyle(fontSize: 12, color: c.fgMuted)),
                        ]),
                      ),
                      IconButton(key: const Key('production-next'), tooltip: tr('prod.nextDay'), icon: const Icon(Icons.chevron_left), onPressed: () => ref.read(productionProvider.notifier).shift(1)),
                    ]),
                  ),
                  if (list.items.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: LinearProgressIndicator(value: list.doneCount / list.items.length, color: c.accent, backgroundColor: c.surface2)),
                  if (state.failure != null && state.failure!.offline) QuietBar(state.failure!.message),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () => ref.read(productionProvider.notifier).open(),
                      child: list.items.isEmpty
                          ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[SizedBox(height: 320, child: CenterNote(tr('prod.noSchedule')))])
                          : ListView(key: const Key('production-list'), physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[
                              for (final i in list.items)
                                ListRow(
                                  key: Key('routine-${i.id}'),
                                  leading: Checkbox(key: Key('routine-check-${i.id}'), value: i.done, onChanged: i.archived ? null : (_) => _tick(i)),
                                  title: i.title,
                                  titleColor: i.done ? c.fgMuted : c.fg,
                                  sub: <String>[
                                    if ((i.assigneeName ?? '').isNotEmpty) '${tr('prod.assignedTo')} ${i.assigneeName}' else tr('prod.unassigned'),
                                    if ((i.departmentName ?? '').isNotEmpty) i.departmentName!,
                                    if (i.archived) tr('prod.dup.archived'),
                                  ].join(' · '),
                                  trailing: i.done ? Text(tr('prod.done'), style: TextStyle(fontSize: 12, color: c.ok)) : null,
                                  onTap: i.archived ? null : () => _tick(i),
                                ),
                            ]),
                    ),
                  ),
                ]),
    );
  }
}
