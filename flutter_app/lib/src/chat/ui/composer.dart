import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../theme/palettes.g.dart' show ZkColors;
import '../../theme/zk_theme.dart';
import '../chat_models.dart';
import '../local_file.dart';
import '../platform.dart';
import 'attachments.dart' show LocalThumb;
import 'emoji_panel.dart';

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

/// The bottom of a conversation: the text field, the tray of files about to go, the emoji panel, and the send / voice button.
///
/// With nothing written the button is the microphone: HOLD to record, let go to send, slide toward the text to throw it away (a short tap only says how). With text or files
/// it is the send button. Every file is checked against the site's limits when it is picked, so the person is told at once, not after an upload.
class Composer extends ConsumerStatefulWidget {
  const Composer({super.key, required this.onSend, required this.onTyping, this.onVoice, this.onGif, this.context, this.onCancelContext, this.initialText = ''});

  /// Called with the trimmed text and the files in the tray. In edit mode it is the new text of the message and no files.
  final void Function(String text, List<LocalFile> files) onSend;
  final void Function(LocalFile voice)? onVoice;
  final void Function(Gif gif)? onGif;
  final VoidCallback onTyping;
  final ComposerContext? context;
  final VoidCallback? onCancelContext;
  final String initialText;

  @override
  ConsumerState<Composer> createState() => ComposerState();
}

enum _Rec { idle, starting, recording }

class ComposerState extends ConsumerState<Composer> {
  late final TextEditingController _controller = TextEditingController(text: widget.initialText);
  final FocusNode _focus = FocusNode();
  DateTime _lastTyping = DateTime.fromMillisecondsSinceEpoch(0);
  bool _hasText = false;
  final List<LocalFile> _files = <LocalFile>[];
  bool _panel = false;

  // recording
  _Rec _rec = _Rec.idle;
  bool _releasedEarly = false;
  bool _willCancel = false;
  final Stopwatch _clock = Stopwatch();
  Timer? _tick;
  late final VoiceRecorder _recorder = ref.read(voiceRecorderProvider);

  @override
  void initState() {
    super.initState();
    _hasText = _controller.text.trim().isNotEmpty;
    _controller.addListener(_changed);
    _focus.addListener(() {
      if (_focus.hasFocus && _panel) setState(() => _panel = false);
    });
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

  bool get _editing => widget.context?.editing == true;

  void _changed() {
    final has = _controller.text.trim().isNotEmpty;
    if (has != _hasText) setState(() => _hasText = has);
    final now = DateTime.now();
    if (has && !_editing && now.difference(_lastTyping) > const Duration(seconds: 4)) {
      _lastTyping = now;
      widget.onTyping();
    }
  }

  bool get _canSend => _hasText || (_files.isNotEmpty && !_editing);

  void _send() {
    final text = _controller.text.trim();
    if (text.isEmpty && (_files.isEmpty || _editing)) return;
    widget.onSend(text, _editing ? const <LocalFile>[] : List<LocalFile>.of(_files));
    _controller.clear();
    setState(() {
      _files.clear();
      _panel = false;
    });
  }

  void _toast(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  // ── files ──────────────────────────────────────────────────────────────────────────────────────────────────

  /// Puts the picked files in the tray: the ones the site would refuse are named at once, and only as many as fit in one message are kept.
  void _take(Iterable<LocalFile> picked) {
    var refused = 0;
    var tooMany = false;
    String? why;
    for (final f in picked) {
      final problem = f.problem();
      if (problem != null) {
        refused++;
        why ??= problem;
        continue;
      }
      if (_files.length >= maxFilesPerMessage) {
        tooMany = true;
        continue;
      }
      _files.add(f);
    }
    if (mounted) setState(() {});
    if (why != null) _toast(tr(why));
    if (tooMany && refused == 0) _toast(tr('chatc.too_many_files'));
  }

  Future<void> _attach() async {
    final picker = ref.read(mediaPickerProvider);
    final room = maxFilesPerMessage - _files.length;
    if (room <= 0) {
      _toast(tr('chatc.too_many_files'));
      return;
    }
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
          ListTile(key: const Key('attach-gallery'), leading: const Icon(Icons.photo_library_rounded), title: Text(tr('chat.f.attach_media')), onTap: () => Navigator.pop(ctx, 'gallery')),
          ListTile(key: const Key('attach-camera'), leading: const Icon(Icons.photo_camera_rounded), title: Text(tr('appshell.chat.attach.camera')), onTap: () => Navigator.pop(ctx, 'camera')),
          ListTile(key: const Key('attach-video'), leading: const Icon(Icons.videocam_rounded), title: Text(tr('appshell.chat.attach.video')), onTap: () => Navigator.pop(ctx, 'video')),
          ListTile(key: const Key('attach-file'), leading: const Icon(Icons.insert_drive_file_rounded), title: Text(tr('chat.f.attach_file')), onTap: () => Navigator.pop(ctx, 'file')),
        ]),
      ),
    );
    if (choice == null || !mounted) return;
    switch (choice) {
      case 'gallery':
        _take(await picker.pickGallery(limit: room));
      case 'camera':
        final f = await picker.takePhoto();
        if (f != null) _take(<LocalFile>[f]);
      case 'video':
        final f = await picker.takeVideo();
        if (f != null) _take(<LocalFile>[f]);
      case 'file':
        _take(await picker.pickFiles(limit: room));
    }
  }

  // ── the voice ──────────────────────────────────────────────────────────────────────────────────────────────

  Future<void> _recStart() async {
    if (_rec != _Rec.idle) return;
    setState(() {
      _rec = _Rec.starting;
      _releasedEarly = false;
      _willCancel = false;
      _panel = false;
    });
    final r = await _recorder.start();
    if (!mounted) return;
    if (r != RecordStart.started) {
      setState(() => _rec = _Rec.idle);
      _toast(tr(switch (r) { RecordStart.denied => 'appshell.chat.mic.denied', RecordStart.busy => 'chat.f.mic.busy', _ => 'chat.f.mic.unavailable' }));
      return;
    }
    _clock
      ..reset()
      ..start();
    _tick = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (!mounted) return;
      if (_clock.elapsed >= maxVoice) {
        unawaited(_recFinish(send: true));
        return;
      }
      setState(() {});
    });
    setState(() => _rec = _Rec.recording);
    // let go before the microphone was ready
    if (_releasedEarly) unawaited(_recFinish(send: !_willCancel));
  }

  void _recMove(double dx) {
    // toward the text is toward the start of the line; away from it is the button's own side
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final toward = rtl ? dx : -dx;
    final will = toward > 90;
    if (will != _willCancel) setState(() => _willCancel = will);
  }

  Future<void> _recFinish({required bool send}) async {
    if (_rec == _Rec.starting) {
      _releasedEarly = true;
      _willCancel = !send;
      return;
    }
    if (_rec != _Rec.recording) return;
    _tick?.cancel();
    _clock.stop();
    final ms = _clock.elapsedMilliseconds;
    setState(() => _rec = _Rec.idle);
    if (!send || ms < 800) {
      await _recorder.cancel();
      if (mounted) _toast(tr(send ? 'chat.f.hold_to_record' : 'tgvoice.cancelling'));
      return;
    }
    final recorded = await _recorder.stop();
    if (!mounted || recorded == null) return;
    final file = recorded.toVoice();
    final problem = file.problem();
    if (problem != null) {
      _toast(tr(problem));
      return;
    }
    widget.onVoice?.call(file);
  }

  @override
  void dispose() {
    _tick?.cancel();
    if (_rec != _Rec.idle) unawaited(_recorder.cancel());
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  // ── the screen ─────────────────────────────────────────────────────────────────────────────────────────────

  void _insert(String text) {
    final sel = _controller.selection;
    final at = sel.isValid ? sel.start : _controller.text.length;
    final end = sel.isValid ? sel.end : _controller.text.length;
    final next = _controller.text.replaceRange(at, end, text);
    _controller.value = TextEditingValue(text: next, selection: TextSelection.collapsed(offset: at + text.length));
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    final ctx = widget.context;
    final recording = _rec != _Rec.idle;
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
            if (_files.isNotEmpty && !recording) _tray(c),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 8, 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: <Widget>[
                if (recording) Expanded(child: _recordingBar(c)) else ...<Widget>[
                  if (!_editing) IconButton(key: const Key('composer-attach'), tooltip: tr('chatc.attach'), icon: const Icon(Icons.attach_file_rounded), onPressed: _attach),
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
                        suffixIcon: IconButton(
                          key: const Key('composer-emoji'),
                          tooltip: tr('appshell.chat.emoji_button'),
                          icon: Icon(_panel ? Icons.keyboard_rounded : Icons.emoji_emotions_outlined),
                          onPressed: () {
                            setState(() => _panel = !_panel);
                            if (_panel) {
                              _focus.unfocus();
                            } else {
                              _focus.requestFocus();
                            }
                          },
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 6),
                _canSend && !recording ? _sendButton(ctx) : (_editing ? const SizedBox.shrink() : _micButton(c)),
              ]),
            ),
            if (_panel && !recording)
              EmojiPanel(onEmoji: _insert, onGif: (g) => widget.onGif?.call(g)),
          ],
        ),
      ),
    );
  }

  Widget _sendButton(ComposerContext? ctx) => IconButton.filled(
        key: const Key('composer-send'),
        tooltip: ctx?.editing == true ? tr('chatc.save') : tr('chatc.send'),
        onPressed: _canSend ? _send : null,
        icon: Icon(ctx?.editing == true ? Icons.check : Icons.send),
      );

  Widget _micButton(ZkColors c) => GestureDetector(
        key: const Key('composer-mic'),
        onTap: () => _toast(tr('chat.f.hold_to_record')),
        onLongPressStart: (_) => unawaited(_recStart()),
        onLongPressMoveUpdate: (d) => _recMove(d.offsetFromOrigin.dx),
        onLongPressEnd: (_) => unawaited(_recFinish(send: !_willCancel)),
        onLongPressCancel: () => unawaited(_recFinish(send: false)),
        child: Semantics(
          button: true,
          label: tr('chat.f.record'),
          child: Container(
            width: _rec == _Rec.idle ? 48 : 64,
            height: _rec == _Rec.idle ? 48 : 64,
            decoration: BoxDecoration(shape: BoxShape.circle, color: _willCancel ? c.danger : c.accent),
            child: Icon(Icons.mic_rounded, color: _willCancel ? c.dangerFg : c.accentFg),
          ),
        ),
      );

  Widget _recordingBar(ZkColors c) {
    final secs = _clock.elapsed.inSeconds;
    return Container(
      key: const Key('recording-bar'),
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(children: <Widget>[
        Icon(Icons.fiber_manual_record_rounded, size: 14, color: c.danger),
        const SizedBox(width: 8),
        Text('${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}', key: const Key('recording-time'), style: TextStyle(fontSize: 16, color: c.fg, fontWeight: FontWeight.w600)),
        const SizedBox(width: 12),
        Expanded(child: Text(_willCancel ? tr('tgvoice.cancelling') : tr('tgvoice.slide_cancel'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: _willCancel ? c.danger : c.fgMuted))),
      ]),
    );
  }

  Widget _tray(ZkColors c) => Container(
        key: const Key('composer-tray'),
        height: 84,
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: _files.length,
          separatorBuilder: (_, _) => const SizedBox(width: 6),
          itemBuilder: (_, i) {
            final f = _files[i];
            return Stack(clipBehavior: Clip.none, children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 72,
                  height: 72,
                  color: c.surface2,
                  child: f.kind == 'IMAGE'
                      ? LocalThumb(path: f.path, kind: f.kind, size: 72)
                      : Column(mainAxisAlignment: MainAxisAlignment.center, children: <Widget>[
                          LocalThumb(path: f.path, kind: f.kind, size: 30),
                          Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: c.fgMuted))),
                        ]),
                ),
              ),
              PositionedDirectional(
                top: -4,
                end: -4,
                child: GestureDetector(
                  key: Key('tray-remove-$i'),
                  onTap: () => setState(() => _files.removeAt(i)),
                  child: Semantics(label: tr('chat.f.remove', {'name': f.name}), button: true, child: Container(width: 22, height: 22, decoration: BoxDecoration(shape: BoxShape.circle, color: c.fg), child: Icon(Icons.close_rounded, size: 14, color: c.surface))),
                ),
              ),
            ]);
          },
        ),
      );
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
