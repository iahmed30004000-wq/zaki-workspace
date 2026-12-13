import '../chat/json.dart';

/// «المستندات» as the site's doors answer them: the text documents of the space the person is in (`GET /api/documents?spaceId=`, `GET /api/documents/<id>`).

class DocListItem {
  DocListItem(this.json);
  final Map<String, dynamic> json;
  String get id => strOr(json, 'id');
  String get title => strOr(json, 'title');
  String get excerpt => strOr(json, 'excerpt');
  bool get shared => boolOf(json, 'sharedWithPartners');
  String? get authorName => strOf(json, 'authorName');
  DateTime? get updatedAt => DateTime.tryParse(strOr(json, 'updatedAt'));
}

class DocList {
  DocList(this.items, this.canCreate, this.spaceId);
  final List<DocListItem> items;
  final bool canCreate;
  final String spaceId;
}

class DocFull {
  DocFull(this.json);
  final Map<String, dynamic> json;
  String get id => strOr(json, 'id');
  String get title => strOr(json, 'title');
  String get content => strOr(json, 'content');
  int get version => intOr(json, 'version', 1);
  bool get shared => boolOf(json, 'sharedWithPartners');
  bool get canWrite => boolOf(json, 'canWrite');
  bool get canManage => boolOf(json, 'canManage');
  bool get archived => boolOf(json, 'archived');
  String? get lastEditorName => strOf(json, 'lastEditorName');
}

class SpaceChoice {
  const SpaceChoice(this.id, this.name);
  final String id;
  final String name;
}
