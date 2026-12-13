import '../../i18n/i18n.dart';
import '../chat_models.dart';

/// The line under a chat's name: who said it and what, in the site's own words. Pure (unit-tested).
class RowPreview {
  const RowPreview({required this.prefix, required this.text, this.deleted = false, this.empty = false});

  /// «أنت:» or the author's name («أحمد:») in a group or a space; empty in a private chat for the other side.
  final String prefix;
  final String text;
  final bool deleted;
  final bool empty;
}

RowPreview previewOf(ChatRow row) {
  final last = row.lastMessage;
  if (last == null) return RowPreview(prefix: '', text: tr('chath.no_messages'), empty: true);
  final prefix = last.mine
      ? '${tr('chatui.row.you')}:'
      : (row.kind == 'DM' || last.authorName.isEmpty ? '' : '${last.authorName}:');
  final p = last.preview;
  if (p == null) return RowPreview(prefix: prefix, text: tr('chatui.row.deleted'), deleted: true);
  final text = switch (last.kind) {
    'VOICE' => tr('chatui.row.voice'),
    'POLL' => tr('chatui.row.poll', <String, Object?>{'text': p}),
    'CARD' => p.isEmpty ? tr('chatui.row.card_plain') : tr('chatui.row.card', <String, Object?>{'text': p}),
    _ => p.trim().isEmpty ? tr('chatui.row.attachment') : p.replaceAll(RegExp(r'\s+'), ' ').trim(),
  };
  return RowPreview(prefix: prefix, text: text);
}

/// The number on a badge: «99+» past ninety-nine (the Android client's rule), never wider than that.
String badgeText(int n) => n > 99 ? '99+' : '$n';
