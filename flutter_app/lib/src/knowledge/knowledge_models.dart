import '../chat/json.dart';
import 'offer_text.dart';

/// «المنتجات» (the product sheets) as the site's doors answer them (`GET /api/knowledge`, `GET /api/knowledge/<id>`). Staff only: an external partner is refused (404). Read-only on the phone.

class SheetRow {
  SheetRow(this.json);
  final Map<String, dynamic> json;
  String get id => strOr(json, 'id');
  String get name => strOr(json, 'name');
  String? get category => strOf(json, 'category');
  String get tagline => strOr(json, 'tagline');
  String? get stockStatus => strOf(json, 'stockStatus');
  bool get inStock => stockStatus == 'in';
  bool get outOfStock => stockStatus == 'out';

  /// The price exactly as the site sent it; null = not sent (never guessed).
  num? get price => json['price'] is num ? json['price'] as num : null;
  String? get currency => strOf(json, 'currency');
  bool get stale => boolOf(json, 'stale');
  bool get missing => boolOf(json, 'missing');
  List<String> get badges => listOfStrings(json, 'badges');
}

class SheetList {
  SheetList(this.json);
  final Map<String, dynamic> json;
  bool get configured => boolOf(json, 'configured');
  List<SheetRow> get sheets => listOfMaps(json, 'sheets').map(SheetRow.new).toList(growable: false);
}

class SheetSection {
  SheetSection(this.json);
  final Map<String, dynamic> json;
  String get title => strOr(json, 'title');
  String get kind => strOr(json, 'kind', 'text');
  String get text => strOr(json, 'text');
  List<String> get items => listOfStrings(json, 'items');
  bool get isEmpty => kind == 'text' ? text.trim().isEmpty : items.isEmpty;
}

class FaqEntry {
  FaqEntry(this.json);
  final Map<String, dynamic> json;
  String get q => strOr(json, 'q');
  String get a => strOr(json, 'a');
}

class Sheet {
  Sheet(this.json);
  final Map<String, dynamic> json;
  String get id => strOr(json, 'id');
  String get name => strOr(json, 'name');
  String? get category => strOf(json, 'category');
  Map<String, dynamic> get _data => mapOf(json, 'data') ?? const <String, dynamic>{};
  String get tagline => strOr(_data, 'tagline');
  List<String> get badges => listOfStrings(_data, 'badges');
  List<SheetSection> get sections => listOfMaps(_data, 'sections').map(SheetSection.new).where((s) => !s.isEmpty).toList(growable: false);
  List<FaqEntry> get faq => listOfMaps(_data, 'faq').map(FaqEntry.new).toList(growable: false);
  String? get caution => strOf(mapOf(_data, 'caution') ?? const <String, dynamic>{}, 'text');
  Map<String, dynamic>? get external => mapOf(json, 'external');
  num? get price => external != null && external!['price'] is num ? external!['price'] as num : null;
  String? get currency => external == null ? null : strOf(external!, 'currency');
  String? get stockStatus => external == null ? null : strOf(external!, 'stockStatus');
  bool get stale => external != null && boolOf(external!, 'stale');
  bool get missing => external != null && strOf(external!, 'missingSince') != null;

  /// The word of one piece the owner's template uses («عبوة» or «قطعة»).
  String get unit => strOr(json, 'unit');

  /// The sentence the owner set for delivery; the product's own flag decides whether it applies.
  String get deliveryLine => strOr(json, 'deliveryLine');

  /// This sheet's own offer message, if the owner wrote one (else the default one).
  String? get offerTemplate => strOf(_data, 'offerMessageTemplate');

  /// The live price and offers as the orders system gave them, or null when the sheet has none.
  OfferSnap? get snapshot => external != null && external!['price'] is num ? OfferSnap(external!) : null;

  /// Every section the sheet has (the copy-all text takes all of them, empty ones add nothing).
  List<SheetSection> get allSections => listOfMaps(_data, 'sections').map(SheetSection.new).toList(growable: false);
}
