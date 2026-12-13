/// Small lenient readers for the site's JSON: a field the server adds never breaks an old app, a missing or mistyped one has a default.
String? strOf(Map<String, dynamic> m, String k) => m[k] is String ? m[k] as String : null;
String strOr(Map<String, dynamic> m, String k, [String d = '']) => m[k] is String ? m[k] as String : d;
bool boolOf(Map<String, dynamic> m, String k, [bool d = false]) => m[k] is bool ? m[k] as bool : d;
int intOr(Map<String, dynamic> m, String k, [int d = 0]) => m[k] is num ? (m[k] as num).toInt() : d;
int? intOrNull(Map<String, dynamic> m, String k) => m[k] is num ? (m[k] as num).toInt() : null;
Map<String, dynamic>? mapOf(Map<String, dynamic> m, String k) => m[k] is Map<String, dynamic> ? m[k] as Map<String, dynamic> : null;

List<Map<String, dynamic>> listOfMaps(Map<String, dynamic> m, String k) {
  final v = m[k];
  if (v is! List) return const <Map<String, dynamic>>[];
  return <Map<String, dynamic>>[for (final e in v) if (e is Map<String, dynamic>) e];
}

List<String> listOfStrings(Map<String, dynamic> m, String k) {
  final v = m[k];
  if (v is! List) return const <String>[];
  return <String>[for (final e in v) if (e is String) e];
}
