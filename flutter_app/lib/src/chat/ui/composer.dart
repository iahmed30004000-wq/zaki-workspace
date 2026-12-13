import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../theme/zk_theme.dart';

/// The line the composer shows above the text field: a reply being written, or a message being edited.
class ComposerContext {
  const ComposerContext.reply({required this.title, required this.text}) : editing = false;
  const ComposerContext.edit({required this.text}) : editing = true, title = '';
  final bool editing;
  final String title;
  final String text;
}

/// Why the person cannot write here, as one of the site's own sentences (`chatc.bar.*`) — or null when they can. Pure.
String? writeBarKey({required bool canPost, required bool closed, required bool muted, required bool oversight, String? postingPolicy}) {
  if (canPost && !closed && !muted && !oversight) return null;
  if (oversight) return 'chatc.bar.oversight';
  if (closed) return 'chatc.bar.closed';
  if (muted) return 'chatc.bar.muted';
  if (postingPolicy == 'ANNOUNCEMENTS' || postingPolicy == 'ADMINS_ONLY') return 'chatc.bar.announcements';
  return 'chatc.bar.denied';
}

/// The bottom of a conversation: the text field, the send button, and the reply / edit line above it.
class Composer extends ConsumerStatefulWidget {
  const Composer({super.key, required this.onSend, required this.onTyping, this.context, this.onCancelContext, this.initialText = ''});

  /// Called with the trimmed text. In edit mode it is the new text of the message.
  final void Function(String text) onSend;
  final VoidCallback onTyping;
  final ComposerContext? context;
  final VoidCallback? onCancelContext;
  final String initialText;

  @override
  ConsumerState<Composer> createState() => ComposerState();
}

class ComposerState extends ConsumerState<Composer> {
  late final TextEditingController _controller = TextEditingController(text: widget.initialText);
  final FocusNode _focus = FocusNode();
  DateTime _lastTyping = DateTime.fromMillisecondsSinceEpoch(0);
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _hasText = _controller.text.trim().isNotEmpty;
    _controller.addListener(_changed);
  }

  @override
  void didUpdateWidget(Composer oldWidget) {
    super.didUpdateWidget(oldWidget);
    // entering edit mode puts the message's text in the field; leaving it empties the field
    if (widget.context?.editing == true && oldWidget.context != widget.context) {
      _controller.text = widget.context!.text;
      _controller.selection = TextSelection.collapsed(offset: _controller.text.length);
      _focus.requestFocus();
    } else if (oldWidget.context?.editing == true && widget.context == null) {
      _controller.clear();
    } else if (widget.context != null && oldWidget.context != widget.context) {
      _focus.requestFocus();
    }
  }

  void _changed() {
    final has = _controller.text.trim().isNotEmpty;
    if (has != _hasText) setState(() => _hasText = has);
    final now = DateTime.now();
    if (has && widget.context?.editing != true && now.difference(_lastTyping) > const Duration(seconds: 4)) {
      _lastTyping = now;
      widget.onTyping();
    }
  }

  void _send() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    widget.onSend(text);
    _controller.clear();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    final ctx = widget.context;
    return Material(
      color: c.surface1,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (ctx != null)
              Container(
                key: const Key('composer-context'),
                padding: const EdgeInsetsDirectional.only(start: 12, end: 4),
                child: Row(children: <Widget>[
                  Icon(ctx.editing ? Icons.edit : Icons.reply, size: 20, color: c.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                      Text(ctx.editing ? tr('chatc.editing') : ctx.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.accent)),
                      Text(ctx.text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: c.fgMuted)),
                    ]),
                  ),
                  IconButton(key: const Key('composer-cancel'), tooltip: ctx.editing ? tr('chatc.cancel') : tr('chatc.cancel_reply'), icon: const Icon(Icons.close), onPressed: widget.onCancelContext),
                ]),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: <Widget>[
                Expanded(
                  child: TextField(
                    key: const Key('composer-field'),
                    controller: _controller,
                    focusNode: _focus,
                    minLines: 1,
                    maxLines: 5,
                    textInputAction: TextInputAction.newline,
                    keyboardType: TextInputType.multiline,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: tr('chatc.message'),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      filled: true,
                      fillColor: c.surface,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton.filled(
                  key: const Key('composer-send'),
                  tooltip: ctx?.editing == true ? tr('chatc.save') : tr('chatc.send'),
                  onPressed: _hasText ? _send : null,
                  icon: Icon(ctx?.editing == true ? Icons.check : Icons.send),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

/// The strip that replaces the composer when the person cannot write: the reason in the site's words, and the button to join when the owner may.
class WriteBar extends ConsumerWidget {
  const WriteBar({super.key, required this.text, this.onJoin, this.joining = false});
  final String text;
  final VoidCallback? onJoin;
  final bool joining;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Material(
      color: c.surface1,
      child: SafeArea(
        top: false,
        child: Container(
          key: const Key('write-bar'),
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(children: <Widget>[
            Expanded(child: Text(text, style: TextStyle(color: c.fgMuted))),
            if (onJoin != null) FilledButton(key: const Key('join-button'), onPressed: joining ? null : onJoin, child: Text(joining ? tr('chatc.joining') : tr('chatc.join'))),
          ]),
        ),
      ),
    );
  }
}
