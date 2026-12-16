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
  bool get isTest => badges.contains('test');
  bool get isNew => badges.contains('new');

  /// The picture that stands for the sheet in the list (its first photo unless the editor chose another), as the file's id: its bytes are `/api/files/<id>/raw`. Null: no picture.
  String? get coverFileId => strOf(json, 'coverFileId');

  /// What an editor still has to fill in (the site tells editors only); empty for a reader.
  List<String> get gaps => listOfStrings(json, 'gaps');
}

class SheetList {
  SheetList(this.json);
  final Map<String, dynamic> json;
  bool get configured => boolOf(json, 'configured');

  /// The person may edit the sheets (the site then also tells what is lacking in each).
  bool get canEdit => boolOf(json, 'canEdit');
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


/// One picture of a sheet (`GET /api/knowledge/<id>/media`): a product photo or a customer's opinion. Its bytes are the library file at [url].
class SheetPicture {
  SheetPicture(this.json);
  final Map<String, dynamic> json;
  String get id => strOr(json, 'id');
  String get caption => strOr(json, 'caption');
  String get url => strOr(json, 'url');
  bool get isCover => boolOf(json, 'isCover');
}

/// The pictures of one sheet: the photos of the product (the gallery) and the customers' opinions (screenshots).
class SheetMedia {
  SheetMedia(this.json);
  final Map<String, dynamic> json;
  List<SheetPicture> get gallery => listOfMaps(json, 'gallery').map(SheetPicture.new).where((p) => p.url.isNotEmpty).toList(growable: false);
  List<SheetPicture> get feedback => listOfMaps(json, 'feedback').map(SheetPicture.new).where((p) => p.url.isNotEmpty).toList(growable: false);
}
