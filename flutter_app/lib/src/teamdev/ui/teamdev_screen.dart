import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../projects/ui/projects_widgets.dart';
import '../../theme/palettes.g.dart' show ZkColors;
import '../../theme/zk_theme.dart';
import '../../work/ui/work_widgets.dart';
import '../teamdev_state.dart';
import '../../theme/glass_head.dart';

/// «الأداء والتطوير» (F6k): the people the viewer reads, each with the score, band and light the site computed for the current period. Read only:
/// reviews, skills and goals stay on the site. ⚠️ The score says «اقتراح النظام» next to the light the supervisor has not set. 🔧 The words are the site's.
class TeamDevScreen extends ConsumerStatefulWidget {
  const TeamDevScreen({super.key});

  @override
  ConsumerState<TeamDevScreen> createState() => _TeamDevScreenState();
}

class _TeamDevScreenState extends ConsumerState<TeamDevScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => ref.read(scoreTableProvider.notifier).refresh()));
  }

  Color _lightColor(ZkColors c, String? light) => switch (light) { 'GREEN' => c.ok, 'AMBER' => c.warn, 'RED' => c.danger, _ => c.fgMuted };

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(scoreTableProvider);
    final c = ref.zk;
    final rows = state.data;
    return Scaffold(
      appBar: GlassHeadBar(head: GlassListHead(backKey: const Key('teamdev-back'), onBack: () => context.canPop() ? context.pop() : context.go('/me'), title: tr('teamdev.title'))),
      body: state.closed
          ? CenterNote(tr('section.view_denied'))
          : rows == null
              ? (state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => ref.read(scoreTableProvider.notifier).refresh()) : const LoadingNote())
              : RefreshIndicator(
                  onRefresh: () => ref.read(scoreTableProvider.notifier).refresh(),
                  child: rows.isEmpty
                      ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[SizedBox(height: 320, child: CenterNote(tr('teamdev.score.nothing')))])
                      : ListView(key: const Key('teamdev-list'), physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[
                          SectionHeading(tr('teamdev.table.title')),
                          if (state.failure != null && state.failure!.offline) QuietBar(state.failure!.message),
                          for (final r in rows)
                            ListRow(
                              key: Key('score-${r.userId}'),
                              leading: Icon(Icons.circle, size: 14, color: _lightColor(c, r.light ?? r.suggestedLight)),
                              title: r.name,
                              sub: <String>[
                                if ((r.jobTitle ?? '').isNotEmpty) r.jobTitle!,
                                if (r.score != null) '${r.score!.round()} ${tr('teamdev.score.value')}' else tr('teamdev.score.nothing'),
                                if (r.band != null && hasWord('teamdev.band.${r.band}')) tr('teamdev.band.${r.band}'),
                              ].join(' · '),
                              trailing: r.light != null && hasWord('teamdev.light.${r.light}')
                                  ? Text(tr('teamdev.light.${r.light}'), key: Key('light-${r.userId}'), style: TextStyle(fontSize: 12, color: _lightColor(c, r.light)))
                                  : (r.suggestedLight != null && hasWord('teamdev.light.${r.suggestedLight}') ? Text('${tr('teamdev.light.system')}: ${tr('teamdev.light.${r.suggestedLight}')}', key: Key('light-${r.userId}'), style: TextStyle(fontSize: 12, color: c.fgMuted)) : null),
                            ),
                        ]),
                ),
    );
  }
}
