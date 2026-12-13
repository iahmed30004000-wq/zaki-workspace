import '../chat/json.dart';

/// One person of the staff directory (`GET /api/people`): only what the site sent. A viewer without the directory switch gets a refusal, never a partial list.
class Person {
  Person(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get name => strOr(json, 'name');
  String? get jobTitle => strOf(json, 'jobTitle');
  String? get role => strOf(json, 'role');
  String? get email => strOf(json, 'email');
  bool get verified => boolOf(json, 'verified');

  /// The site's word for the rank (`role.owner` …), or empty when the site did not send one.
  String get roleWord => role == null ? '' : 'role.${role!.toLowerCase()}';
}
