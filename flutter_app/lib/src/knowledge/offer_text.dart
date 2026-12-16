import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../i18n/i18n.dart';
import 'knowledge_models.dart';

/// EVERY TEXT THE «انسخي» BUTTONS COPY, the site's own builders ported line for line (`src/lib/cards/copy-text.ts`, `src/lib/oms/snapshot.ts`): the offer message filled from
/// the LIVE price, «انسخي الكل» with the ticked parts, the numbered/lined sections, the age of the price. Pure: plain text, Western digits, no markup. What they never do:
/// put the team's caution in a text for a customer, print a price that is stale or missing (the offer message refuses instead), or print a number in Arabic-Indic digits.
/// Every Arabic word comes from the generated dictionary (the same words as the site's); the placeholders of the template are the dictionary's too.

/// The clock the age of a price is read against (a test sets its own).
final knowledgeNowProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// A price older than this is stale (the site's `STALE_AFTER_MS`).
const Duration staleAfter = Duration(minutes: 30);

/// The orders system's snapshot of a product, as the sheet carries it (`external`).
class OfferSnap {
  OfferSnap(this.json);
  final Map<String, dynamic> json;

  double get price => json['price'] is num ? (json['price'] as num).toDouble() : 0;
  String get currency => json['currency'] is String ? json['currency'] as String : '';
  String? get link => json['link'] is String && (json['link'] as String).trim().isNotEmpty ? (json['link'] as String).trim() : null;
  bool get deliveryIncluded => json['deliveryIncluded'] == true;
  bool get gone => json['missingSince'] is String;
  DateTime? get fetchedAt => json['fetchedAt'] is String ? DateTime.tryParse(json['fetchedAt'] as String) : null;
  List<OfferOne> get offers => <OfferOne>[
        if (json['offers'] is List)
          for (final o in json['offers'] as List)
            if (o is Map<String, dynamic>) OfferOne(o),
      ];
}

class OfferOne {
  OfferOne(this.json);
  final Map<String, dynamic> json;
  String get title => json['title'] is String ? json['title'] as String : '';
  num get quantity => json['quantity'] is num ? json['quantity'] as num : 0;
  num? get free => json['freeQuantity'] is num ? json['freeQuantity'] as num : null;
  double get price => json['price'] is num ? (json['price'] as num).toDouble() : 0;
  DateTime? get expiresAt => json['expiresAt'] is String ? DateTime.tryParse(json['expiresAt'] as String) : null;
}

/// 20 → «20», 12.99 → «12.99», 12.5 → «12.5» (cents are never rounded away).
String fmtMoney(double v) {
  final r = (v * 100).round() / 100;
  return r == r.truncateToDouble() ? r.truncate().toString() : r.toString();
}

/// A price DERIVED for one piece (an offer divided by its pieces): one decimal at most, 13.333 → «13.3».
String fmtPiece(double v) {
  final r = (v * 10).round() / 10;
  return r == r.truncateToDouble() ? r.truncate().toString() : r.toString();
}

String _currencyWord(String currency) => hasWord('knowledge.currency.$currency') ? tr('knowledge.currency.$currency') : currency;

String withCurrency(double value, String currency, [String Function(double) format = fmtMoney]) {
  final word = _currencyWord(currency);
  final n = format(value);
  return word == r'$' || word == '€' ? '$n$word' : (word.isNotEmpty ? '$n $word' : n);
}

bool _isPack(String unit) => unit == tr('appshell.offer.unit_pack');
String _unitWord(String unit) => tr(_isPack(unit) ? 'knowledge.unit.pack' : 'knowledge.unit.piece');

/// The price part of one offer: «عبوتين + هدية — 40$ · العبوة 13.3$» — the price of one piece only when the gift units are known.
String offerLine(OfferOne o, String currency, String unit) {
  final free = o.free;
  final head = o.title.isNotEmpty ? o.title : '${o.quantity} $unit';
  final price = withCurrency(o.price, currency);
  if (free == null) return '$head — $price';
  final pieces = o.quantity + free;
  return pieces > 0 ? '$head — $price · ${_unitWord(unit)} ${withCurrency(o.price / pieces, currency, fmtPiece)}' : '$head — $price';
}

/// No snapshot, a broken date, or one older than 30 minutes is stale. A date in the future (a skewed clock) is not.
bool isStalePrice(OfferSnap? s, DateTime now) {
  final at = s?.fetchedAt;
  return at == null || now.difference(at) > staleAfter;
}

/// «آخر تحديث قبل …» for a chip, Western digits.
String staleNote(OfferSnap? s, DateTime now) {
  final at = s?.fetchedAt;
  if (at == null) return tr('oms.stale.never');
  final minutes = now.difference(at).inMinutes < 0 ? 0 : now.difference(at).inMinutes;
  if (minutes < 60) return tr('appshell.offer.age_minutes', <String, Object?>{'n': minutes});
  final hours = minutes ~/ 60;
  return hours < 48 ? tr('appshell.offer.age_hours', <String, Object?>{'n': hours}) : tr('appshell.offer.age_days', <String, Object?>{'n': hours ~/ 24});
}

sealed class OfferMessage {
  const OfferMessage();
}

class OfferOk extends OfferMessage {
  const OfferOk(this.text);
  final String text;
}

/// [reason]: `no_price` or `stale`.
class OfferRefused extends OfferMessage {
  const OfferRefused(this.reason);
  final String reason;
}

/// «انسخي رسالة العرض»: the template filled from the LIVE snapshot. No snapshot, no price, or a product gone from the orders system → `no_price`; older than 30 minutes →
/// `stale`. An offer whose end date has passed is left out. The template is read in ONE pass: a value that looks like a placeholder is never expanded again, and a line whose
/// placeholder has nothing behind it is dropped whole.
OfferMessage buildOfferMessage({required String name, required String tagline, required String unit, required OfferSnap? snapshot, String? deliveryLine, String? template, required DateTime now}) {
  final snap = snapshot;
  if (snap == null || !(snap.price > 0) || snap.gone) return const OfferRefused('no_price');
  if (isStalePrice(snap, now)) return const OfferRefused('stale');
  final live = snap.offers.where((o) => o.expiresAt == null || o.expiresAt!.isAfter(now)).toList();
  final known = live.where((o) => o.free != null && o.quantity + o.free! > 0).toList();
  final double? cheapest = known.isEmpty ? null : known.map((o) => o.price / (o.quantity + o.free!)).reduce((a, b) => a < b ? a : b);
  final delivery = snap.deliveryIncluded && (deliveryLine ?? '').isNotEmpty ? deliveryLine! : '';
  final values = <String, String>{
    tr('appshell.offer.ph.name'): name,
    tr('appshell.offer.ph.desc'): tagline,
    tr('appshell.offer.ph.unit_price'): '${_unitWord(unit)} ${withCurrency(snap.price, snap.currency)}',
    tr('appshell.offer.ph.offers'): live.map((o) => offerLine(o, snap.currency, unit)).join('\n'),
    tr('appshell.offer.ph.piece_price'): cheapest == null ? '' : withCurrency(cheapest, snap.currency, fmtPiece),
    tr('appshell.offer.ph.delivery'): delivery,
  };
  final base = (template ?? '').trim().isNotEmpty ? template! : tr('appshell.offer.template');
  final lines = <String>[];
  for (final line in base.split('\n')) {
    var empty = false;
    final filled = line.replaceAllMapped(RegExp(r'\{[^{}\n]+\}'), (m) {
      final token = m[0]!;
      if (!values.containsKey(token)) return token;
      final v = values[token] ?? '';
      if (v.isEmpty) empty = true;
      return v;
    });
    if (!empty) lines.add(filled);
  }
  return OfferOk(lines.join('\n').replaceAll(RegExp(r'\n{3,}'), '\n\n').trim());
}

/// A section as it is copied: its title first, then chips on one line, steps as numbered lines, or the text. Empty when it has nothing.
String sectionText(SheetSection s) {
  if (s.kind == 'text') return s.text.isNotEmpty ? '${s.title}\n${s.text}' : '';
  final items = s.items;
  if (items.isEmpty) return '';
  if (s.kind == 'chips') return '${s.title}\n${items.join('\u060C ')}';
  return '${s.title}\n${<String>[for (var i = 0; i < items.length; i++) '${i + 1}. ${items[i]}'].join('\n')}';
}

/// The parts «انسخي الكل» can include, in the site's order.
const List<String> copyParts = <String>['description', 'sections', 'price', 'link'];

/// «انسخي الكل ▾»: the ticked parts in a fixed order. The caution is NEVER among them. A price that is missing or stale is left out and [priceSkipped] says why.
({String text, String? priceSkipped}) buildCopyAll({
  required String name,
  required String tagline,
  required String unit,
  required OfferSnap? snapshot,
  String? deliveryLine,
  required DateTime now,
  required List<SheetSection> sections,
  required Set<String> parts,
}) {
  final blocks = <String>[];
  String? priceSkipped;
  if (parts.contains('description')) {
    final head = <String>[name, tagline].where((x) => x.isNotEmpty).join('\n');
    if (head.isNotEmpty) blocks.add(head);
  }
  if (parts.contains('sections')) {
    for (final s in sections) {
      final t = sectionText(s);
      if (t.isNotEmpty) blocks.add(t);
    }
  }
  if (parts.contains('price')) {
    final tpl = '${tr('appshell.offer.ph.unit_price')}\n${tr('appshell.offer.ph.offers')}\n${tr('appshell.offer.ph.delivery')}';
    final offer = buildOfferMessage(name: name, tagline: tagline, unit: unit, snapshot: snapshot, deliveryLine: deliveryLine, template: tpl, now: now);
    switch (offer) {
      case OfferOk(:final text):
        blocks.add(text);
      case OfferRefused(:final reason):
        priceSkipped = reason;
    }
  }
  if (parts.contains('link') && snapshot?.link != null) blocks.add(snapshot!.link!);
  return (text: blocks.join('\n\n'), priceSkipped: priceSkipped);
}
