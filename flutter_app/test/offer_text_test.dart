import 'package:flutter_test/flutter_test.dart';
import 'package:zaki_workspace/src/knowledge/knowledge_models.dart';
import 'package:zaki_workspace/src/knowledge/offer_text.dart';

/// The site's `tests/copy-text.test.ts`, case by case: the app builds the SAME texts (plain, Western digits, never the caution, never a stale or missing price).
final DateTime now = DateTime.utc(2026, 11, 17, 12);

OfferSnap snap({double price = 20, String currency = 'USD', List<Map<String, dynamic>> offers = const <Map<String, dynamic>>[], bool? delivery, String? link, int ageMinutes = 5, bool gone = false}) => OfferSnap(<String, dynamic>{
      'price': price,
      'currency': currency,
      'offers': offers,
      'stockStatus': 'in_stock',
      'deliveryIncluded': ?delivery,
      'link': ?link,
      'fetchedAt': now.subtract(Duration(minutes: ageMinutes)).toIso8601String(),
      if (gone) 'missingSince': now.toIso8601String(),
    });

SheetSection section(String kind, String title, {String? text, List<String>? items}) => SheetSection(<String, dynamic>{'kind': kind, 'title': title, 'text': ?text, 'items': ?items});

final List<SheetSection> sections = <SheetSection>[
  section('chips', 'لشو بينفع', items: <String>['آلام الظهر', 'شد عضلي']),
  section('steps', 'طريقة الاستعمال', items: <String>['نظّف المكان', 'دلّك دقيقتين']),
  section('text', 'كيف بيشتغل', text: 'بيدفّي العضلة'),
  section('chips', 'المكونات'),
];

OfferMessage offer({OfferSnap? snapshot, String? template, String? delivery, DateTime? at}) =>
    buildOfferMessage(name: 'حراك', tagline: 'زيت مساج دافي', unit: 'عبوة', snapshot: snapshot, deliveryLine: delivery, template: template, now: at ?? now);

String? textOf(OfferMessage m) => m is OfferOk ? m.text : null;

void main() {
  group('a section', () {
    test('chips are one line joined with «، », steps are numbered, the title comes first', () {
      expect(sectionText(sections[0]), 'لشو بينفع\nآلام الظهر، شد عضلي');
      expect(sectionText(sections[1]), 'طريقة الاستعمال\n1. نظّف المكان\n2. دلّك دقيقتين');
      expect(sectionText(sections[2]), 'كيف بيشتغل\nبيدفّي العضلة');
    });
    test('an empty section copies nothing', () => expect(sectionText(sections[3]), ''));
  });

  group('money', () {
    test('a price keeps its cents (two decimals at most), a price derived for one piece has one decimal, Western digits', () {
      expect(fmtMoney(20), '20');
      expect(fmtMoney(13.333), '13.33');
      expect(fmtMoney(12.5), '12.5');
      expect(fmtPiece(13.333), '13.3');
      expect(fmtPiece(20), '20');
    });
    test('the price of one piece in an offer shows only when the gift units are known', () {
      expect(offerLine(OfferOne(<String, dynamic>{'title': 'عبوتين + هدية', 'quantity': 2, 'freeQuantity': 1, 'price': 40}), 'USD', 'عبوة'), 'عبوتين + هدية — 40\$ · العبوة 13.3\$');
      expect(offerLine(OfferOne(<String, dynamic>{'title': 'عبوتين', 'quantity': 2, 'price': 36}), 'USD', 'عبوة'), 'عبوتين — 36\$');
      expect(offerLine(OfferOne(<String, dynamic>{'title': 'قطعتين', 'quantity': 2, 'freeQuantity': 0, 'price': 50}), 'USD', 'قطعة'), 'قطعتين — 50\$ · القطعة 25\$');
    });
  });

  group('the offer message', () {
    test('is built from the live prices', () {
      final r = offer(snapshot: snap(offers: <Map<String, dynamic>>[<String, dynamic>{'title': 'عبوتين + هدية', 'quantity': 2, 'freeQuantity': 1, 'price': 40}], delivery: true), delivery: 'توصيل مجاني · دفع عند الاستلام');
      expect(textOf(r), 'حراك\nزيت مساج دافي\n\nالعبوة 20\$\nعبوتين + هدية — 40\$ · العبوة 13.3\$\nتوصيل مجاني · دفع عند الاستلام');
    });
    test('leaves no empty line for a placeholder with nothing behind it', () {
      expect(textOf(offer(snapshot: snap())), 'حراك\nزيت مساج دافي\n\nالعبوة 20\$');
    });
    test('delivery appears only when the product says so', () {
      expect(textOf(offer(snapshot: snap(delivery: false), delivery: 'توصيل مجاني')), isNot(contains('توصيل')));
    });
    test('the placeholders of the owner\'s own template are filled, the cheapest piece too', () {
      final r = offer(
        template: '{الاسم} بـ {سعر_الواحدة} وبالعرض القطعة بـ {سعر_القطعة_بالعرض}',
        snapshot: snap(offers: <Map<String, dynamic>>[
          <String, dynamic>{'title': 'x', 'quantity': 2, 'freeQuantity': 1, 'price': 40},
          <String, dynamic>{'title': 'y', 'quantity': 1, 'freeQuantity': 0, 'price': 18},
        ]),
      );
      expect(textOf(r), 'حراك بـ العبوة 20\$ وبالعرض القطعة بـ 13.3\$');
    });
    test('a value that looks like a placeholder is never expanded again', () {
      final r = buildOfferMessage(name: '{الوصف}', tagline: 'وصف', unit: 'عبوة', snapshot: snap(), template: '{الاسم}', now: now);
      expect(textOf(r), '{الوصف}');
    });
    test('an offer whose end date has passed is left out', () {
      final r = offer(snapshot: snap(offers: <Map<String, dynamic>>[
        <String, dynamic>{'title': 'قديم', 'quantity': 2, 'price': 30, 'expiresAt': now.subtract(const Duration(days: 1)).toIso8601String()},
        <String, dynamic>{'title': 'حيّ', 'quantity': 3, 'price': 45, 'expiresAt': now.add(const Duration(days: 1)).toIso8601String()},
      ]));
      expect(textOf(r), allOf(contains('حيّ — 45\$'), isNot(contains('قديم'))));
    });
    test('refuses with no snapshot, no price, or a product gone from the orders system', () {
      for (final s in <OfferSnap?>[null, snap(price: 0), snap(gone: true)]) {
        final r = offer(snapshot: s);
        expect(r is OfferRefused && r.reason == 'no_price', isTrue);
      }
    });
    test('refuses a snapshot older than 30 minutes, and says why; 30 exactly still counts', () {
      final late = offer(snapshot: snap(ageMinutes: 31));
      expect(late is OfferRefused && late.reason == 'stale', isTrue);
      expect(offer(snapshot: snap(ageMinutes: 30)), isA<OfferOk>());
    });
  });

  group('«انسخي الكل»', () {
    ({String text, String? priceSkipped}) all(Set<String> parts, OfferSnap? s) => buildCopyAll(name: 'حراك', tagline: 'زيت مساج دافي', unit: 'عبوة', snapshot: s, now: now, sections: sections, parts: parts);

    test('copies the ticked parts in a fixed order', () {
      final r = all(copyParts.toSet(), snap(link: 'https://shop.example.test/p'));
      expect(r.priceSkipped, isNull);
      expect(r.text.split('\n\n'), <String>['حراك\nزيت مساج دافي', 'لشو بينفع\nآلام الظهر، شد عضلي', 'طريقة الاستعمال\n1. نظّف المكان\n2. دلّك دقيقتين', 'كيف بيشتغل\nبيدفّي العضلة', 'العبوة 20\$', 'https://shop.example.test/p']);
    });
    test('a stale price is left out and the reason is returned', () {
      final r = all(<String>{'description', 'price'}, snap(ageMinutes: 40));
      expect(r.priceSkipped, 'stale');
      expect(r.text, 'حراك\nزيت مساج دافي');
    });
    test('uses no Arabic-Indic digit anywhere', () => expect(all(copyParts.toSet(), snap()).text, isNot(matches(RegExp('[٠-٩]')))));
  });

  group('the age of the price', () {
    test('minutes, hours, days — and «no fresh price» when the time is unknown', () {
      expect(staleNote(snap(ageMinutes: 5), now), 'آخر تحديث قبل 5 دقيقة');
      expect(staleNote(snap(ageMinutes: 120), now), 'آخر تحديث قبل 2 ساعة');
      expect(staleNote(snap(ageMinutes: 60 * 72), now), 'آخر تحديث قبل 3 يوم');
      expect(staleNote(null, now), 'ما في سعر محدّث');
    });
  });
}
