/// The chat a path opens (`/chat/<id>`), or null. Pure.
String? chatIdOfPath(String path) {
  final m = RegExp(r'^/chat/([^/?#]+)').firstMatch(path);
  return m == null ? null : Uri.decodeComponent(m.group(1)!);
}
