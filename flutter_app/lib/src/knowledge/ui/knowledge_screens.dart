import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../files/ui/library_tabs.dart';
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
import '../knowledge_models.dart';
import 'sheet_copy.dart';
import 'sheet_media.dart';
import 'sheet_cover.dart';
import '../knowledge_state.dart';
import '../../theme/glass_head.dart';

String moneyText(num value, String? currency) {
  final n = value == value.roundToDouble() ? value.round().toString() : (((value * 100).round()) / 100).toString();
  final word = currency != null && hasWord('knowledge.currency.$currency') ? tr('knowledge.currency.$currency') : (currency ?? '');
  return word.isEmpty ? n : (word == r'$' || word == '€' ? '$n$word' : '$n $word');
}

String? stockText(String? status) => status == 'in' ? tr('knowledge.stock.in') : status == 'out' ? tr('knowledge.stock.out') : null;

/// «المنتجات» (F6d): the company's product sheets, read only on the phone — name, category, line, stock, and the price only when the orders system sent one (⚠️ marked when it is old).
class KnowledgeScreen extends ConsumerStatefulWidget {
  const KnowledgeScreen({super.key});

  @override
  ConsumerState<KnowledgeScreen> createState() => _KnowledgeScreenState();
}

class _KnowledgeScreenState extends ConsumerState<KnowledgeScreen> {
  final TextEditingController _q = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => ref.read(sheetsProvider.notifier).refresh()));
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _search(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => unawaited(ref.read(sheetsProvider.notifier).refresh(q: text)));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(sheetsProvider);
    final c = ref.zk;
    final list = state.data;
    final shown = list == null ? const <SheetRow>[] : applyFilter(list.sheets, ref.watch(filterProvider(sheetsSpec.key)), sheetsSpec);
    return Scaffold(
      appBar: GlassHeadBar(head: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[GlassListHead(backKey: const Key('knowledge-back'), onBack: context.canPop() ? () => context.pop() : null, title: tr('knowledge.title')), const SizedBox(height: 6), const LibraryTabs(current: LibraryTab.knowledge)])),
      body: state.closed
          ? CenterNote(tr('section.view_denied'))
          : Column(children: <Widget>[
              Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 4), child: TextField(key: const Key('knowledge-search'), controller: _q, onChanged: _search, decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: tr('knowledge.search'), border: const OutlineInputBorder(), isDense: true))),
              if (list != null && list.sheets.isNotEmpty) FilterBar<SheetRow>(spec: sheetsSpec, items: list.sheets, search: false),
              Expanded(
                child: list == null
                    ? (state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => ref.read(sheetsProvider.notifier).refresh(q: _q.text)) : const LoadingNote())
                    : RefreshIndicator(
                        onRefresh: () => ref.read(sheetsProvider.notifier).refresh(q: _q.text),
                        child: list.sheets.isEmpty
                            ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[SizedBox(height: 320, child: CenterNote(_q.text.trim().isEmpty ? tr('knowledge.empty') : tr('knowledge.no_match')))])
                            : shown.isEmpty
                                ? const FilterNoResult(filterKey: 'sheets')
                                : ListView(key: const Key('sheets-list'), physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[
                                for (final s in shown)
                                  ListRow(
                                    key: Key('sheet-${s.id}'),
                                    leading: SheetCover(key: Key('sheet-cover-${s.id}'), fileId: s.coverFileId),
                                    title: s.name,
                                    sub: <String>[
                                      if (s.isTest) tr('knowledge.badge.test'),
                                      if (s.isNew) tr('knowledge.badge.new'),
                                      if (s.gaps.isNotEmpty) tr('knowledge.filter.lacking'),
                                      if (s.category != null) s.category!,
                                      if (s.tagline.isNotEmpty) s.tagline,
                                    ].join(' · '),
                                    trailing: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: <Widget>[
                                      if (s.price != null) Text(moneyText(s.price!, s.currency), key: Key('sheet-price-${s.id}'), style: TextStyle(fontSize: 13, color: s.stale ? c.warn : c.fg)),
                                      if (s.price == null) Text(tr('knowledge.no_price_short'), style: TextStyle(fontSize: 12, color: c.fgMuted)),
                                      if (stockText(s.stockStatus) != null) Text(stockText(s.stockStatus)!, style: TextStyle(fontSize: 11, color: s.outOfStock ? c.danger : c.ok)),
                                    ]),
                                    onTap: () => context.push('/product/${s.id}'),
                                  ),
                              ]),
                      ),
              ),
            ]),
    );
  }
}

/// One product sheet: its line, the price (with the old-price warning and its fix), the sections, the customers' questions, the team's note. A text is copied with the button beside it (the price only when it is fresh).
class SheetScreen extends ConsumerStatefulWidget {
  const SheetScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<SheetScreen> createState() => _SheetScreenState();
}

class _SheetScreenState extends ConsumerState<SheetScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => ref.read(sheetProvider(widget.id).notifier).refresh()));
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) toast(context, tr('knowledge.copied'));
  }

  Widget _copyable(String text, Key key, {TextStyle? style}) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        Expanded(child: Text(text, style: style)),
        IconButton(key: key, tooltip: tr('knowledge.copy'), icon: const Icon(Icons.copy, size: 18), onPressed: () => _copy(text)),
      ]);

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(sheetProvider(widget.id));
    final s = state.data;
    final c = ref.zk;
    return Scaffold(
      appBar: GlassHeadBar(head: GlassPageHead(backKey: const Key('sheet-back'), onBack: () => context.canPop() ? context.pop() : context.go('/knowledge'), title: s?.name ?? tr('knowledge.title'))),
      body: s == null
          ? (state.closed ? CenterNote(tr('section.view_denied')) : state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => ref.read(sheetProvider(widget.id).notifier).refresh()) : const LoadingNote())
          : RefreshIndicator(
              onRefresh: () => ref.read(sheetProvider(widget.id).notifier).refresh(),
              child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: <Widget>[
                SheetPhotos(id: widget.id, name: s.name),
                if (s.category != null) Text(s.category!, style: TextStyle(fontSize: 12, color: c.fgMuted)),
                if (s.tagline.isNotEmpty) _copyable(s.tagline, const Key('copy-tagline'), style: TextStyle(fontSize: 15, color: c.fg)),
                const SizedBox(height: 8),
                if (s.price != null) ...<Widget>[
                  Row(children: <Widget>[
                    Text('${tr('knowledge.price')}: ${moneyText(s.price!, s.currency)}', key: const Key('sheet-price'), style: TextStyle(fontWeight: FontWeight.w600, color: c.fg)),
                    if (stockText(s.stockStatus) != null) Padding(padding: const EdgeInsetsDirectional.only(start: 12), child: Text(stockText(s.stockStatus)!, style: TextStyle(fontSize: 12, color: s.stockStatus == 'out' ? c.danger : c.ok))),
                  ]),
                  if (s.stale)
                    Container(
                      key: const Key('sheet-stale'),
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: c.warn.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8), border: Border.all(color: c.warn.withValues(alpha: 0.4))),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[Text(tr('appshell.knowledge.stale_warn'), style: TextStyle(fontSize: 13, color: c.fg)), const SizedBox(height: 4), Text('🔧 ${tr('knowledge.ask_owner_refresh')}', style: TextStyle(fontSize: 13, color: c.fgMuted))]),
                    ),
                ] else
                  Text('${tr('knowledge.no_price')} · ${tr('knowledge.no_price_fix')}', key: const Key('sheet-no-price'), style: TextStyle(fontSize: 13, color: c.fgMuted)),
                if (s.missing) Padding(padding: const EdgeInsets.only(top: 8), child: Text(tr('appshell.knowledge.missing_warn'), key: const Key('sheet-missing'), style: TextStyle(fontSize: 13, color: c.warn))),
                SheetCopyBar(sheet: s),
                if (s.caution != null)
                  Container(
                    key: const Key('sheet-caution'),
                    margin: const EdgeInsets.only(top: 12),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: c.warn.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[Text(tr('knowledge.caution_title'), style: TextStyle(fontWeight: FontWeight.w600, color: c.fg)), Text(s.caution!, style: TextStyle(color: c.fg)), const SizedBox(height: 4), Text(tr('knowledge.caution_note'), style: TextStyle(fontSize: 11, color: c.fgMuted))]),
                  ),
                for (var i = 0; i < s.sections.length; i++) ...<Widget>[
                  SectionHeading(s.sections[i].title),
                  if (s.sections[i].kind == 'text')
                    _copyable(s.sections[i].text, Key('copy-section-$i'))
                  else
                    for (final item in s.sections[i].items) Padding(padding: const EdgeInsets.only(bottom: 2), child: Text('• $item', style: TextStyle(color: c.fg))),
                ],
                if (s.faq.isNotEmpty) ...<Widget>[
                  SectionHeading(tr('knowledge.faq')),
                  for (var i = 0; i < s.faq.length; i++) ExpansionTile(key: Key('faq-$i'), title: Text(s.faq[i].q), childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 8), expandedCrossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[_copyable(s.faq[i].a, Key('copy-faq-$i'))]),
                ],
                SheetFeedback(id: widget.id, name: s.name),
              ]),
            ),
    );
  }
}
