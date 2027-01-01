/// What a message menu hands back (the menu itself is `message_overlay.dart`, the site's phone menu).
///
/// The six reactions on top of the message menu: the site's own six (`CHAT_REACTIONS` in `src/lib/chat-reactions.ts`;
/// `tests/flutter-quick-reactions.test.ts` fails when they differ).
const List<String> quickReactions = <String>['👍', '❤️', '😂', '🎉', '🔥', '👀'];

enum MessageAction { reply, copy, copyLink, edit, delete, pin, unpin, forward, select, saveGif, remind, mustRead, reactMore, note, removePreview, hide }

/// What the person chose in the message menu: a reaction, or one of the actions.
class MessageChoice {
  const MessageChoice.action(MessageAction this.action) : emoji = null;
  const MessageChoice.react(String this.emoji) : action = null;
  final MessageAction? action;
  final String? emoji;
}
