import '../chat/json.dart';

/// «الموافقات» as the site's doors answer them (`GET /api/approvals?view=`, `GET /api/approvals/[id]`). The server cuts what the person may not see (an amount, the invoice
/// photo) and says so in `amountHidden`; the phone never asks for it another way. An approval only records a decision: nothing here moves money.

class PersonRef {
  PersonRef(this.json);
  final Map<String, dynamic> json;
  String get id => strOr(json, 'id');
  String get name => strOr(json, 'name');
}

class ApprovalItem {
  ApprovalItem(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get workspaceId => strOr(json, 'workspaceId');
  String get workspaceName => strOr(json, 'workspaceName');
  String get title => strOr(json, 'title');
  String get status => strOr(json, 'status', 'PENDING');
  int get version => intOr(json, 'version', 1);
  String get requester => strOr(mapOf(json, 'requester') ?? const <String, dynamic>{}, 'name');
  String? get waitingOn => mapOf(json, 'waitingOn') == null ? null : strOf(mapOf(json, 'waitingOn')!, 'name');
  DateTime? get createdAt => DateTime.tryParse(strOr(json, 'createdAt'));
  DateTime? get decidedAt => DateTime.tryParse(strOr(json, 'decidedAt'));
  bool get amountHidden => boolOf(json, 'amountHidden');
  int? get amountMinor => mapOf(json, 'amount') == null ? null : intOr(mapOf(json, 'amount')!, 'minor');
  String? get currency => mapOf(json, 'amount') == null ? null : strOf(mapOf(json, 'amount')!, 'currency');
  bool get fromForm => boolOf(json, 'fromForm');
  List<Step> get steps => listOfMaps(json, 'steps').map(Step.new).toList(growable: false);
}

/// One link of the chain: the approver, their place and where they stand.
class Step {
  Step(this.json);
  final Map<String, dynamic> json;

  String get approver => strOr(mapOf(json, 'approver') ?? const <String, dynamic>{}, 'name');
  String get status => strOr(json, 'status', 'PENDING');
  String? get reason => strOf(json, 'reason');
  DateTime? get decidedAt => DateTime.tryParse(strOr(json, 'decidedAt'));
}

class ApprovalFile {
  ApprovalFile(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get name => strOr(json, 'name');
  String get mimeType => strOr(json, 'mimeType');
  int get size => intOr(json, 'size');

  /// The site's one file door; it lets in exactly the people who may read the request.
  String get url => strOr(json, 'url');
}

class ApprovalDetail extends ApprovalItem {
  ApprovalDetail(super.json);

  String get details => strOr(json, 'details');
  List<Step> get chain => listOfMaps(json, 'stepsDetail').map(Step.new).toList(growable: false);
  List<ApprovalFile> get files => listOfMaps(json, 'attachments').map(ApprovalFile.new).toList(growable: false);
  String? get formName => strOf(mapOf(json, 'form') ?? const <String, dynamic>{}, 'name');
  int get earlierVersions => listOfMaps(json, 'previous').length;
  Map<String, dynamic> get _you => mapOf(json, 'you') ?? const <String, dynamic>{};
  bool get canDecide => boolOf(_you, 'canDecide');
  bool get canCancel => boolOf(_you, 'canCancel');
  bool get canResubmit => boolOf(_you, 'canResubmit');
  bool get oversight => boolOf(_you, 'oversight');
}

class Approver {
  Approver(this.json);
  final Map<String, dynamic> json;
  String get id => strOr(json, 'id');
  String get name => strOr(json, 'name');
}

/// «ما في مبلغ»: the site's `fmtMinor`, integer arithmetic only (an amount is whole units and two decimals): 1250 → «12.50», 100000 → «1000».
String fmtMinorText(int minor) {
  if (minor < 0) return '';
  final whole = minor ~/ 100;
  final cents = minor % 100;
  final digits = whole.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  return cents == 0 ? digits : '$digits.${cents.toString().padLeft(2, '0')}';
}
