import '../chat/json.dart';

/// «الدليل» as the site's phone doors answer it (`GET /api/guide`, `GET /api/guide/[slug]`). The words of the articles are the site's own, written there; the phone only draws them.

class GuideEntry {
  GuideEntry(this.json);
  final Map<String, dynamic> json;

  String get slug => strOr(json, 'slug');
  String get title => strOr(json, 'title');
  String get summary => strOr(json, 'summary');
  String get text => strOr(json, 'text');
  List<String> get keywords => listOfStrings(json, 'keywords');
  bool get badge => boolOf(json, 'badge');
}

/// One block of an article: `h`, `p`, `steps`, `list`, `tip`, `warn` (with its `fix`) or `keys`.
class GuideBlock {
  GuideBlock(this.json);
  final Map<String, dynamic> json;

  String get type => strOr(json, 'type');
  String get text => strOr(json, 'text');
  String? get title => strOf(json, 'title');
  String get fix => strOr(json, 'fix');
  List<String> get items => listOfStrings(json, 'items');
  List<String> get keys => listOfStrings(json, 'keys');
}

class GuideLink {
  GuideLink(this.json);
  final Map<String, dynamic> json;
  String get slug => strOr(json, 'slug');
  String get title => strOr(json, 'title');
}

class GuideArticle {
  GuideArticle(this.json);
  final Map<String, dynamic> json;

  Map<String, dynamic> get _a => mapOf(json, 'article') ?? const <String, dynamic>{};
  String get slug => strOr(_a, 'slug');
  String get title => strOr(_a, 'title');
  String get summary => strOr(_a, 'summary');
  List<GuideBlock> get blocks => listOfMaps(_a, 'blocks').map(GuideBlock.new).toList(growable: false);
  String? get ctaHref => strOf(mapOf(_a, 'cta') ?? const <String, dynamic>{}, 'href');
  String? get ctaLabel => strOf(mapOf(_a, 'cta') ?? const <String, dynamic>{}, 'label');
  GuideLink? get prev => mapOf(json, 'prev') == null ? null : GuideLink(mapOf(json, 'prev')!);
  GuideLink? get next => mapOf(json, 'next') == null ? null : GuideLink(mapOf(json, 'next')!);
}
