import '../chat/json.dart';

/// «العملاء» as the site's doors answer them (`/api/crm/customers`, `/api/crm/opportunities`). ⚠️ A customer is private data: nothing of it is kept on the phone (no local copy), and an opportunity's value is shown only when the site sends one (the site sends none without the prices permission).

const List<String> opportunityStages = <String>['LEAD', 'QUALIFIED', 'PROPOSAL', 'NEGOTIATION', 'WON', 'LOST'];

String stageWord(String stage) => 'crm.stage_${stage.toLowerCase()}';

class Customer {
  Customer(this.json);
  final Map<String, dynamic> json;
  String get id => strOr(json, 'id');
  String get name => strOr(json, 'name');
  String? get company => strOf(json, 'company');
  String? get email => strOf(json, 'email');
  String? get phone => strOf(json, 'phone');
  String? get notes => strOf(json, 'notes');
  List<Opportunity> get opportunities => listOfMaps(json, 'opportunities').map(Opportunity.new).toList(growable: false);
}

class Opportunity {
  Opportunity(this.json);
  final Map<String, dynamic> json;
  String get id => strOr(json, 'id');
  String get customerId => strOr(json, 'customerId');
  String get title => strOr(json, 'title');
  String get stage => strOr(json, 'stage', 'LEAD');
  String? get notes => strOf(json, 'notes');
  String get customerName => strOr(mapOf(json, 'customer') ?? const <String, dynamic>{}, 'name');

  /// The value exactly as the site sent it; null means «not shown to this person».
  num? get value => json['value'] is num ? json['value'] as num : (json['value'] is String ? num.tryParse(json['value'] as String) : null);

  Opportunity withStage(String s) => Opportunity(<String, dynamic>{...json, 'stage': s});
}
