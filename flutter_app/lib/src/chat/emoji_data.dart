/// The emoji of the picker and the way a message of emoji alone is drawn. Pure.
///
/// Zaki's own stickers are the site's: a message keeps one as a short code (`:zaki_smile:`), never a picture, and the picture is a public file of the site
/// (`/brand/zaki-emojis/<id>.webp`). `tests/flutter-zaki-emoji.test.ts` fails when this list and the site's differ.
library;

const List<String> zakiMoodIds = <String>[
  'smile', 'laugh', 'joy', 'love', 'wink', 'cool', 'thinking', 'idea', 'surprised', 'sad', 'cry', 'angry', 'sleepy', 'confused', 'shy', 'wow', //
  'hello', 'like', 'clap', 'heart', 'party', 'cheer', 'rocket', 'king', 'coffee', 'money', 'fire', 'working', 'search', 'salute', 'thanks', 'kiss',
];

String zakiCode(String id) => ':zaki_$id:';
String zakiPath(String id) => '/brand/zaki-emojis/$id.webp';

final RegExp _wholeCode = RegExp(r'^:zaki_([a-z_]{2,24}):$');

/// The id of a known Zaki sticker when [text] is that code and nothing else; null otherwise.
String? wholeZakiId(String? text) {
  final id = _wholeCode.firstMatch((text ?? '').trim())?.group(1);
  return id != null && zakiMoodIds.contains(id) ? id : null;
}

/// The groups of the picker (their names are the dictionary's, in the screen): a compact set that every phone since Android 8 draws.
const List<List<String>> emojiGroups = <List<String>>[
  <String>['😀', '😃', '😄', '😁', '😆', '😅', '😂', '🤣', '🙂', '😉', '😊', '😇', '🥰', '😍', '🤩', '😘', '😋', '😛', '😜', '🤪', '🤗', '🤔', '🤐', '😐', '😑', '😶', '🙄', '😏', '😴', '😌', '😔', '😪', '🤤', '😷', '🤒', '🤕', '🤢', '🤧', '🥵', '🥶', '😵', '🤯', '🤠', '🥳', '😎', '🤓', '😕', '😟', '🙁', '😮', '😯', '😲', '😳', '🥺', '😦', '😧', '😨', '😰', '😥', '😢', '😭', '😱', '😖', '😣', '😞', '😓', '😩', '😫', '🥱', '😤', '😡', '😠', '🤬'],
  <String>['👍', '👎', '👌', '✌️', '🤞', '🤟', '🤘', '🤙', '👈', '👉', '👆', '👇', '☝️', '✋', '🤚', '🖐️', '🖖', '👋', '🤝', '👏', '🙌', '👐', '🤲', '🙏', '✍️', '💪', '🦾', '👀', '👂', '👃', '🧠', '👶', '🧑', '👨', '👩', '🧔', '👴', '👵'],
  <String>['❤️', '🧡', '💛', '💚', '💙', '💜', '🖤', '🤍', '🤎', '💔', '❣️', '💕', '💞', '💓', '💗', '💖', '💘', '💝', '💯', '💢', '💥', '💫', '💦', '💨', '🔥', '✨', '⭐', '🌟', '🎉', '🎊', '🎈', '🎁', '🏆', '🥇', '⚽', '🏀', '🎮', '🎵', '🎶'],
  <String>['🐶', '🐱', '🐭', '🐹', '🐰', '🦊', '🐻', '🐼', '🐨', '🐯', '🦁', '🐮', '🐷', '🐸', '🐵', '🐔', '🐧', '🐦', '🦅', '🦉', '🐴', '🦄', '🐝', '🦋', '🐢', '🐍', '🐬', '🐳', '🌹', '🌸', '🌻', '🌴', '🌵', '🍀'],
  <String>['🍎', '🍊', '🍋', '🍌', '🍉', '🍇', '🍓', '🍒', '🍑', '🥭', '🍍', '🥥', '🥝', '🍅', '🥑', '🌽', '🥕', '🍕', '🍔', '🍟', '🌭', '🥙', '🌮', '🍗', '🍖', '🍚', '🍞', '🧀', '🍰', '🍩', '🍪', '🍫', '🍿', '☕', '🍵', '🥤', '🍽️'],
  <String>['🚗', '🚕', '🚌', '🚑', '🚒', '🚚', '✈️', '🚀', '🚁', '⛵', '🏠', '🏢', '🏥', '🏫', '🕌', '⛰️', '🌍', '🌙', '☀️', '⛅', '🌧️', '⛈️', '❄️', '🌈', '📱', '💻', '⌨️', '🖨️', '📷', '🎥', '📞', '💡', '🔋', '🔑', '🔒', '📌', '📎', '✏️', '📝', '📅', '📊', '📈', '💰', '💳', '✅', '❌', '⚠️', '❓', '❗', '➕', '➖', '🔔', '🔇'],
];

/// Group icons: the first emoji of each group.
List<String> get emojiGroupIcons => <String>[for (final g in emojiGroups) g.first];

bool _isEmojiRune(int r) =>
    (r >= 0x1F300 && r <= 0x1FAFF) || (r >= 0x2600 && r <= 0x27BF) || (r >= 0x2B00 && r <= 0x2BFF) || (r >= 0x1F1E6 && r <= 0x1F1FF) || r == 0x2764 || r == 0x203C || r == 0x2049 || r == 0x2122 || r == 0x2139 || (r >= 0x2190 && r <= 0x21FF) || r == 0x3030 || r == 0x303D;

bool _isJoiner(int r) => r == 0xFE0F || r == 0x200D || (r >= 0x1F3FB && r <= 0x1F3FF) || r == 0x20E3;

/// How many emoji a text is made of when it is NOTHING but emoji (and spaces) — at most [limit]; otherwise null. A message of one to three emoji is drawn large, like Telegram.
int? emojiOnlyCount(String? text, {int limit = 3}) {
  final t = (text ?? '').trim();
  if (t.isEmpty || t.length > 40) return null;
  var count = 0;
  var afterJoiner = false;
  for (final r in t.runes) {
    if (r == 0x20) continue;
    if (_isJoiner(r)) {
      afterJoiner = r == 0x200D;
      continue;
    }
    if (!_isEmojiRune(r)) return null;
    if (!afterJoiner) count++;
    afterJoiner = false;
  }
  return count >= 1 && count <= limit ? count : null;
}
