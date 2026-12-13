import '../chat/json.dart';

/// One signed-in device of the person (`GET /api/me/sessions`). The site never sends the cookie; the user agent is only a hint, so the phone shows the times and says «هالجهاز» for this one.
class DeviceSession {
  DeviceSession(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  bool get current => boolOf(json, 'current');
  DateTime? get createdAt => DateTime.tryParse(strOr(json, 'createdAt'));
  DateTime? get lastSeenAt => DateTime.tryParse(strOr(json, 'lastSeenAt'));
  String? get userAgent => strOf(json, 'userAgent');

  /// Opened from this very app (the site's own words call it «تطبيق ذكي على أندرويد»).
  bool get fromApp {
    final ua = (userAgent ?? '').toLowerCase();
    return ua.contains('dart') || ua.contains('zaki');
  }
}
