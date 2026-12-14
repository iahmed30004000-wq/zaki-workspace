import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../chat/chat_state.dart' show chatRepositoryProvider;
import '../../filters/filter_bar.dart';
import '../../filters/filter_state.dart';
import '../../filters/list_filter.dart';
import '../../filters/list_specs.dart';
import '../../i18n/i18n.dart';
import '../../net/api_result.dart';
import '../../projects/ui/projects_widgets.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/work_widgets.dart';
import '../people_models.dart';
import '../people_state.dart';
import '../../theme/glass_head.dart';

/// «الناس» (F6h): the staff directory the site shows to whoever holds the directory switch — name, title, rank, e-mail — read only. A tap opens a private chat when the site allows it.
class PeopleScreen extends ConsumerStatefulWidget {
  const PeopleScreen({super.key});

  @override
  ConsumerState<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends ConsumerState<PeopleScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => ref.read(peopleProvider.notifier).refresh()));
  }

  Future<void> _chat(Person p) async {
    final r = await ref.read(chatRepositoryProvider).openDm(p.id);
    if (!mounted) return;
    switch (r) {
      case Ok(:final value):
        unawaited(context.push('/chat/$value'));
      case Err(:final failure):
        toast(context, failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(peopleProvider);
    final c = ref.zk;
    final all = state.data;
    final shown = all == null ? const <Person>[] : applyFilter(all, ref.watch(filterProvider(peopleSpec.key)), peopleSpec);
    return Scaffold(
      appBar: GlassHeadBar(head: GlassListHead(backKey: const Key('people-back'), onBack: () => context.canPop() ? context.pop() : context.go('/me'), title: tr('teams.title'))),
      body: Column(children: <Widget>[
        if (all != null && all.isNotEmpty) FilterBar<Person>(spec: peopleSpec, items: all),
        if (state.failure != null && state.failure!.offline && all != null) QuietBar(state.failure!.message),
        Expanded(
          child: state.closed
              ? CenterNote(tr('section.view_denied'))
              : all == null
                  ? (state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => ref.read(peopleProvider.notifier).refresh()) : const LoadingNote())
                  : RefreshIndicator(
                      onRefresh: () => ref.read(peopleProvider.notifier).refresh(),
                      child: all.isEmpty
                          ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[SizedBox(height: 320, child: CenterNote(tr('members.dir_empty')))])
                          : shown.isEmpty
                              ? const FilterNoResult(filterKey: 'people')
                              : ListView(key: const Key('people-list'), physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[
                                  for (final p in shown)
                                    ListRow(
                                      key: Key('person-${p.id}'),
                                      leading: CircleAvatar(radius: 18, backgroundColor: c.surface2, child: Text(p.name.isEmpty ? '' : p.name.characters.first, style: TextStyle(color: c.fg))),
                                      title: p.name,
                                      sub: <String>[if ((p.jobTitle ?? '').isNotEmpty) p.jobTitle!, if ((p.email ?? '').isNotEmpty) p.email!].join(' · '),
                                      trailing: p.roleWord.isNotEmpty && hasWord(p.roleWord) ? Text(tr(p.roleWord), style: TextStyle(fontSize: 12, color: c.fgMuted)) : null,
                                      onTap: () => _chat(p),
                                    ),
                                ]),
                    ),
        ),
      ]),
    );
  }
}
