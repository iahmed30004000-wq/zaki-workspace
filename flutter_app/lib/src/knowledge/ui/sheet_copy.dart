import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../providers.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/work_widgets.dart';
import '../knowledge_models.dart';
import '../knowledge_state.dart';
import '../offer_text.dart';

const String _partsKey = 'knowledge.copyparts';

/// THE COPY BUTTONS OF A SHEET, as the site's reading view has them: the price chips with the age of the price, «انسخي رسالة العرض» (refuses a stale or missing price and
/// says why, with the fix), «انسخي الكل ▾» (the parts the person ticks, remembered on the phone), and «انسخي رابط المنتج». Each copy is counted for the editors, best effort.
/// The texts are `offer_text.dart`'s, the site's own builders.
class SheetCopyBar extends ConsumerStatefulWidget {
  const SheetCopyBar({super.key, required this.sheet});

  final Sheet sheet;

  @override
  ConsumerState<SheetCopyBar> createState() => _SheetCopyBarState();
}

class _SheetCopyBarState extends ConsumerState<SheetCopyBar> {
  Set<String> _parts = copyParts.toSet();
  bool _open = false;
  Timer? _tick;

  DateTime _now() => ref.read(knowledgeNowProvider)();

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    // the age of the price is read again every minute: a sheet left open turns stale on its own
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final saved = await ref.read(kvStoreProvider).read(_partsKey);
      if (saved is String && mounted) {
        final chosen = saved.split(',').where(copyParts.contains).toSet();
        setState(() => _parts = chosen);
      }
    } catch (_) {
      // a broken saved choice is ignored
    }
  }

  Future<void> _toggle(String part) async {
    final next = <String>{..._parts};
    if (!next.remove(part)) next.add(part);
    setState(() => _parts = next);
    try {
      await ref.read(kvStoreProvider).write(_partsKey, copyParts.where(next.contains).join(','));
    } catch (_) {
      // the choice just is not remembered
    }
  }

  Future<void> _copy(String text, String what) async {
    if (text.isEmpty) return;
    var ok = true;
    try {
      await Clipboard.setData(ClipboardData(text: text));
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    toast(context, tr(ok ? 'knowledge.copied' : 'knowledge.copy_failed'));
    if (ok) unawaited(ref.read(knowledgeRepositoryProvider).copied(widget.sheet.id, what));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.sheet;
    final c = ref.zk;
    final snap = s.snapshot;
    final now = _now();
    final stale = snap == null ? true : isStalePrice(snap, now);
    final unit = s.unit.isEmpty ? tr('appshell.offer.unit_pack') : s.unit;
    final offer = buildOfferMessage(name: s.name, tagline: s.tagline, unit: unit, snapshot: snap, deliveryLine: s.deliveryLine, template: s.offerTemplate, now: now);
    Widget chip(String text, {Key? key}) => Container(key: key, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(20)), child: Text(text, style: TextStyle(fontSize: 13, color: c.fg)));
    return Column(key: const Key('sheet-copy-bar'), crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
      if (snap != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: <Widget>[
            for (var i = 0; i < snap.offers.length; i++) chip(offerLine(snap.offers[i], snap.currency, unit), key: Key('sheet-offer-$i')),
            if (snap.deliveryIncluded && s.deliveryLine.isNotEmpty) chip(s.deliveryLine, key: const Key('sheet-delivery')),
            Text(staleNote(snap, now), key: const Key('sheet-age'), style: TextStyle(fontSize: 12, color: stale ? c.warn : c.fgMuted)),
          ]),
        ),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: <Widget>[
        if (offer is OfferOk) FilledButton.icon(key: const Key('copy-offer'), icon: const Icon(Icons.copy, size: 18), onPressed: () => _copy(offer.text, 'offer'), label: Text(tr('knowledge.copy_offer'))),
        OutlinedButton.icon(
          key: const Key('copy-all-toggle'),
          icon: Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 18),
          onPressed: () => setState(() => _open = !_open),
          label: Text(tr('knowledge.copy_all')),
        ),
        if (snap?.link != null) OutlinedButton.icon(key: const Key('copy-link'), icon: const Icon(Icons.link_rounded, size: 18), onPressed: () => _copy(snap!.link!, 'link'), label: Text(tr('knowledge.copy_link'))),
      ]),
      if (offer is OfferRefused && offer.reason == 'stale')
        Container(
          key: const Key('copy-offer-stale'),
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: c.warn.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8), border: Border.all(color: c.warn.withValues(alpha: 0.4))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[Text(tr('oms.stale.refuse'), style: TextStyle(fontSize: 13, color: c.warn)), const SizedBox(height: 4), Text('🔧 ${tr('knowledge.ask_owner_refresh')}', style: TextStyle(fontSize: 13, color: c.fgMuted))]),
        ),
      if (_open)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Material(
          key: const Key('copy-all-panel'),
          color: c.surface2,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            for (final p in copyParts)
              CheckboxListTile(
                key: Key('copy-part-$p'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _parts.contains(p),
                onChanged: (_) => _toggle(p),
                title: Text(tr('knowledge.part.$p'), style: TextStyle(fontSize: 14, color: c.fg)),
              ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton(
                key: const Key('copy-all-go'),
                onPressed: _parts.isEmpty
                    ? null
                    : () {
                        final r = buildCopyAll(name: s.name, tagline: s.tagline, unit: unit, snapshot: snap, deliveryLine: s.deliveryLine, now: _now(), sections: s.allSections, parts: _parts);
                        if (r.priceSkipped != null) toast(context, tr(r.priceSkipped == 'stale' ? 'oms.stale.refuse' : 'knowledge.no_price'));
                        unawaited(_copy(r.text, 'all'));
                        setState(() => _open = false);
                      },
                child: Text(tr('knowledge.copy')),
              ),
            ),
          ]),
          ),
        ),
        ),
    ]);
  }
}
