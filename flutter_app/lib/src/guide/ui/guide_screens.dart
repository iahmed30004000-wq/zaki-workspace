import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../filters/filter_bar.dart';
import '../../filters/filter_state.dart';
import '../../filters/list_filter.dart';
import '../../filters/list_specs.dart';
import '../../i18n/i18n.dart';
import '../../projects/ui/projects_widgets.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/work_widgets.dart';
import '../../work/work_text.dart';
import '../guide_models.dart';
import '../guide_state.dart';
import '../../theme/glass_head.dart';

/// «الدليل» (F6i): the short Arabic articles of the site, with search. The words are the site's own.
class GuideScreen extends ConsumerStatefulWidget {
  const GuideScreen({super.key});

  @override
  ConsumerState<GuideScreen> createState() => _GuideScreenState();
}

class _GuideScreenState extends ConsumerState<GuideScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => ref.read(guideProvider.notifier).refresh()));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(guideProvider);
    final c = ref.zk;
    final all = state.data;
    final shown = all == null ? const <GuideEntry>[] : applyFilter(all, ref.watch(filterProvider(guideSpec.key)), guideSpec);
    return Scaffold(
      appBar: GlassHeadBar(head: GlassListHead(backKey: const Key('guide-back'), onBack: () => context.canPop() ? context.pop() : context.go('/me'), title: tr('guide.title'))),
      body: Column(children: <Widget>[
        if (all != null && all.isNotEmpty) FilterBar<GuideEntry>(spec: guideSpec, items: all),
        if (state.failure != null && state.failure!.offline && all != null) QuietBar(state.failure!.message),
        Expanded(
          child: state.closed
              ? CenterNote(tr('section.view_denied'))
              : all == null
                  ? (state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => ref.read(guideProvider.notifier).refresh()) : const LoadingNote())
                  : RefreshIndicator(
                      onRefresh: () => ref.read(guideProvider.notifier).refresh(),
                      child: shown.isEmpty
                          ? (all.isEmpty ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[SizedBox(height: 320, child: CenterNote(tr('guide.search.empty')))]) : const FilterNoResult(filterKey: 'guide'))
                          : ListView(key: const Key('guide-list'), physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[
                              Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 4), child: Text(tr('guide.subtitle'), style: TextStyle(fontSize: 13, color: c.fgMuted))),
                              for (final e in shown) ListRow(key: Key('guide-${e.slug}'), title: e.title, sub: e.summary, trailing: const Icon(Icons.chevron_left), onTap: () => context.push('/guide/${e.slug}')),
                            ]),
                    ),
        ),
      ]),
    );
  }
}

/// One article: headings, paragraphs, numbered steps, lists, tips and warnings (⚠️ with its 🔧).
class GuideArticleScreen extends ConsumerStatefulWidget {
  const GuideArticleScreen({super.key, required this.slug});
  final String slug;

  @override
  ConsumerState<GuideArticleScreen> createState() => _GuideArticleScreenState();
}

class _GuideArticleScreenState extends ConsumerState<GuideArticleScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => ref.read(guideArticleProvider(widget.slug).notifier).refresh()));
  }

  Widget _block(GuideBlock b) {
    final c = ref.zk;
    switch (b.type) {
      case 'h':
        return Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 4), child: Text(b.text, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.fg)));
      case 'p':
        return Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 4), child: Text(b.text, style: TextStyle(fontSize: 15, height: 1.6, color: c.fg)));
      case 'steps':
      case 'list':
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            if (b.title != null) Text(b.title!, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fg)),
            for (var i = 0; i < b.items.length; i++)
              Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Text('${b.type == 'steps' ? '${i + 1}.' : '•'} ${b.items[i]}', style: TextStyle(fontSize: 15, height: 1.5, color: c.fg))),
          ]),
        );
      case 'tip':
        return _box(c.info, b.text);
      case 'warn':
        return _box(c.warn, '⚠️ ${b.text}\n🔧 ${b.fix}');
      default:
        return b.text.isEmpty ? const SizedBox.shrink() : Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 4), child: Text(b.text, style: TextStyle(fontSize: 14, color: c.fgMuted)));
    }
  }

  Widget _box(Color tone, String text) => Container(
        margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: tone.withValues(alpha: 0.1), border: Border.all(color: tone.withValues(alpha: 0.4)), borderRadius: BorderRadius.circular(8)),
        child: Text(text, style: TextStyle(fontSize: 14, height: 1.5, color: ref.zk.fg)),
      );

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(guideArticleProvider(widget.slug));
    final c = ref.zk;
    final a = state.data;
    final cta = a?.ctaHref == null ? null : appRouteOf(a!.ctaHref);
    return Scaffold(
      appBar: GlassHeadBar(head: GlassPageHead(backKey: const Key('guide-article-back'), onBack: () => context.canPop() ? context.pop() : context.go('/guide'), title: a?.title ?? tr('guide.title'))),
      body: state.closed
          ? CenterNote(tr('guide.not_found'))
          : a == null
              ? (state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => ref.read(guideArticleProvider(widget.slug).notifier).refresh()) : const LoadingNote())
              : ListView(key: const Key('guide-article'), padding: const EdgeInsets.only(bottom: 24), children: <Widget>[
                  Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4), child: Text(a.title, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: c.fg))),
                  if (a.summary.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: Text(a.summary, style: TextStyle(fontSize: 14, color: c.fgMuted))),
                  for (final b in a.blocks) _block(b),
                  if (cta != null) Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 4), child: Align(alignment: AlignmentDirectional.centerStart, child: FilledButton(key: const Key('guide-cta'), onPressed: () => context.push(cta), child: Text(a.ctaLabel ?? '')))),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
                    child: Row(children: <Widget>[
                      if (a.prev != null) TextButton(key: const Key('guide-prev'), onPressed: () => context.pushReplacement('/guide/${a.prev!.slug}'), child: Text('${tr('guide.article.prev')}: ${a.prev!.title}')),
                      const Spacer(),
                      if (a.next != null) TextButton(key: const Key('guide-next'), onPressed: () => context.pushReplacement('/guide/${a.next!.slug}'), child: Text('${tr('guide.article.next')}: ${a.next!.title}')),
                    ]),
                  ),
                ]),
    );
  }
}
