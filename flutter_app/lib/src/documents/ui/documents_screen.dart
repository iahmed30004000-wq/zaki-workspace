import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../files/ui/library_tabs.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../filters/filter_bar.dart';
import '../../filters/filter_state.dart';
import '../../filters/list_filter.dart';
import '../../filters/list_specs.dart';
import '../../i18n/dates.dart';
import '../../i18n/i18n.dart';
import '../../projects/ui/projects_widgets.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/task_sheets.dart';
import '../../work/ui/work_widgets.dart';
import '../documents_models.dart';
import '../documents_state.dart';
import '../../theme/glass.dart';
import '../../theme/glass_head.dart';

/// «المستندات» (F6c): the text documents of the space the person is in, the freshest first; a new one asks for its title and opens it.
class DocumentsScreen extends ConsumerStatefulWidget {
  const DocumentsScreen({super.key});

  @override
  ConsumerState<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends ConsumerState<DocumentsScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => ref.read(documentsProvider.notifier).refresh()));
  }

  Future<void> _add() async {
    final title = await askText(context, title: tr('docs.new_title_label'), hint: tr('docs.new_title_ph'), confirm: tr('docs.create'));
    if (title == null || title.trim().isEmpty || !mounted) return;
    final out = await ref.read(documentsProvider.notifier).create(title);
    if (!mounted) return;
    if (!out.ok) {
      toastFailure(context, out.failure!);
      return;
    }
    if (out.id != null && out.id!.isNotEmpty) unawaited(context.push('/document/${out.id}'));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(documentsProvider);
    final c = ref.zk;
    final list = state.list;
    final shown = list == null ? const <DocListItem>[] : applyFilter(list.items, ref.watch(filterProvider(documentsSpec.key)), documentsSpec);
    return Scaffold(
      appBar: GlassHeadBar(head: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[GlassListHead(backKey: const Key('documents-back'), onBack: context.canPop() ? () => context.pop() : null, title: tr('docs.title')), const SizedBox(height: 6), const LibraryTabs(current: LibraryTab.documents)])),
      // the round «new» button comes in still when the phone asks for less motion (D1 §5)
      floatingActionButtonAnimator: floatingMotion(context),
      // the bar of the places stands at the foot (this is a tab of the library): the button rises above it
      floatingActionButton: list != null && list.canCreate
          ? Padding(padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom), child: GlassButton(key: const Key('document-new'), icon: Icons.add_rounded, label: tr('docs.new'), size: GlassSpec.fab, iconSize: 28, tone: GlassTone.accent, onPressed: _add))
          : null,
      body: state.closed
          ? CenterNote(tr('section.view_denied'))
          : state.noSpace
              ? CenterNote(tr('docs.no_space'), key: const Key('documents-no-space'))
              : list == null
                  ? (state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => ref.read(documentsProvider.notifier).refresh()) : const LoadingNote())
                  : Column(children: <Widget>[
                      if (list.items.isNotEmpty) FilterBar<DocListItem>(spec: documentsSpec, items: list.items),
                      Expanded(child: RefreshIndicator(
                      onRefresh: () => ref.read(documentsProvider.notifier).refresh(),
                      child: list.items.isEmpty
                          ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[SizedBox(height: 320, child: CenterNote(tr('docs.empty'), hint: list.canCreate ? tr('docs.empty_hint') : null))])
                          : shown.isEmpty
                              ? const FilterNoResult(filterKey: 'documents')
                              : ListView(key: const Key('documents-list'), physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[
                              if (state.space != null && state.space!.name.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 4), child: Text(tr('docs.subtitle', <String, Object?>{'space': state.space!.name}), style: TextStyle(fontSize: 12, color: c.fgMuted))),
                              for (final d in shown)
                                ListRow(
                                  key: Key('doc-${d.id}'),
                                  title: d.title.isEmpty ? tr('docs.untitled') : d.title,
                                  sub: <String>[if (d.excerpt.isNotEmpty) d.excerpt, if (d.shared) tr('docs.badge_shared'), if (d.updatedAt != null) tr('docs.updated', <String, Object?>{'when': fmtListTime(d.updatedAt!)})].join(' · '),
                                  trailing: const Icon(Icons.chevron_left),
                                  onTap: () => context.push('/document/${d.id}'),
                                ),
                            ]),
                    )),
                    ]),
    );
  }
}
