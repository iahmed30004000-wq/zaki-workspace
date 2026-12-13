import '../chat/json.dart';

/// «حملاتي» as the site's doors answer them (`GET /api/campaigns/mine`, `GET /api/campaigns/<id>`): the campaigns the person owns, and one with its dated items. A partner is refused (403).

class CampaignRow {
  CampaignRow(this.json);
  final Map<String, dynamic> json;
  String get id => strOr(json, 'id');
  String get title => strOr(json, 'title');
  String get status => strOr(json, 'status', 'DRAFT');
  DateTime? get start => DateTime.tryParse(strOr(json, 'startDate'));
  DateTime? get end => DateTime.tryParse(strOr(json, 'endDate'));
  String get departmentName => strOr(mapOf(json, 'department') ?? const <String, dynamic>{}, 'name');
  int get itemCount => intOr(mapOf(json, '_count') ?? const <String, dynamic>{}, 'items');
}

class CampaignItem {
  CampaignItem(this.json);
  final Map<String, dynamic> json;
  String get id => strOr(json, 'id');
  String get title => strOr(json, 'title');
  DateTime? get due => DateTime.tryParse(strOr(json, 'dueDate'));
  bool get done => strOf(json, 'doneAt') != null;
  String? get taskId => strOf(mapOf(json, 'task') ?? const <String, dynamic>{}, 'id');
}

class CampaignDetail {
  CampaignDetail(this.json);
  final Map<String, dynamic> json;
  String get id => strOr(json, 'id');
  String get title => strOr(json, 'title');
  String? get description => strOf(json, 'description');
  String get status => strOr(json, 'status', 'DRAFT');
  String get priority => strOr(json, 'priority', 'NORMAL');
  DateTime? get start => DateTime.tryParse(strOr(json, 'startDate'));
  DateTime? get end => DateTime.tryParse(strOr(json, 'endDate'));
  String get departmentName => strOr(mapOf(json, 'department') ?? const <String, dynamic>{}, 'name');
  List<CampaignItem> get items => listOfMaps(json, 'items').map(CampaignItem.new).toList(growable: false);
}

String campaignStatusWord(String status) => 'camp.status_${status.toLowerCase()}';
