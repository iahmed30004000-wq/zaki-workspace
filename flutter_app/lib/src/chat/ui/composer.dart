import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../theme/palettes.g.dart' show ZkColors;
import '../../theme/glass.dart';
import '../../theme/zk_theme.dart';
import '../chat_models.dart';
import '../local_file.dart';
import '../platform.dart';
import 'attachments.dart' show LocalThumb;
import 'emoji_panel.dart';
import '../../work/ui/work_widgets.dart' show toast, toastTo;
import '../../theme/sheets.dart';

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
  const Composer({super.key, required this.onSend, required this.onTyping, this.onVoice, this.onGif, this.context, this.onCancelContext, this.initialText = '', this.voiceNotes = true});

  /// Called with the trimmed text and the files in the tray. In edit mode it is the new text of the message and no files.
  final void Function(String text, List<LocalFile> files) onSend;
  final void Function(LocalFile voice)? onVoice;

  /// The company's voice notes are on (the header's `voiceNotes`): the mic stands beside the field while it is empty.
  final bool voiceNotes;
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

  /// Nothing typed and nothing in the tray (the ↑ key edits the last message only then).
  bool get isEmpty => !_hasText && _files.isEmpty;
  final List<LocalFile> _files = <LocalFile>[];
  bool _panel = false;

  // recording
  _Rec _rec = _Rec.idle;
  bool _releasedEarly = false;
  bool _willCancel = false;

  /// The take goes on without the finger (the site's mobile composer: a tap on the mic starts it locked; sliding up while holding locks it) and has its own
  /// buttons — bin, pause, send. [_paused]: nothing is captured and no time counts until «متابعة».
  bool _locked = false;
  bool _paused = false;
  bool _forceEnd = false;
  final Stopwatch _clock = Stopwatch();
  Timer? _tick;

  /// The loudness of the last moments (0..100), drawn as the take's live wave; and where it is listened to.
  final List<int> _wave = <int>[];
  StreamSubscription<int>? _levelSub;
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

  /// A word of the composer, said on the page. Nothing when the page is gone (the person left while a picker or the microphone was answering).
  void _toast(String text) {
    if (mounted) toast(context, text);
  }

  // ── files ──────────────────────────────────────────────────────────────────────────────────────────────────

  /// Puts the picked files in the tray: the ones the site would refuse are named at once, and only as many as fit in one message are kept.
  void _take(Iterable<LocalFile> picked, ScaffoldMessengerState messenger) {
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
    // said through the messenger taken before the picker opened: a refusal of a file the person just chose is still said when they have left the
    // conversation meanwhile (the policy of step 7h)
    if (why != null) toastTo(messenger, tr(why));
    if (tooMany && refused == 0) toastTo(messenger, tr('chatc.too_many_files'));
  }

  Future<void> _attach() async {
    final picker = ref.read(mediaPickerProvider);
    final messenger = ScaffoldMessenger.of(context);
    final room = maxFilesPerMessage - _files.length;
    if (room <= 0) {
      _toast(tr('chatc.too_many_files'));
      return;
    }
    final camera = ref.read(cameraOfferedProvider);
    final choice = await showZkSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
          ListTile(key: const Key('attach-gallery'), leading: const Icon(Icons.photo_library_rounded), title: Text(tr('chat.f.attach_media')), onTap: () => Navigator.pop(ctx, 'gallery')),
          if (camera) ListTile(key: const Key('attach-camera'), leading: const Icon(Icons.photo_camera_rounded), title: Text(tr('appshell.chat.attach.camera')), onTap: () => Navigator.pop(ctx, 'camera')),
          if (camera) ListTile(key: const Key('attach-video'), leading: const Icon(Icons.videocam_rounded), title: Text(tr('appshell.chat.attach.video')), onTap: () => Navigator.pop(ctx, 'video')),
          if (camera) ListTile(key: const Key('attach-round'), leading: const Icon(Icons.motion_photos_on_rounded), title: Text(tr('appshell.chat.attach.round')), onTap: () => Navigator.pop(ctx, 'round')),
          ListTile(key: const Key('attach-file'), leading: const Icon(Icons.insert_drive_file_rounded), title: Text(tr('chat.f.attach_file')), onTap: () => Navigator.pop(ctx, 'file')),
        ]),
      ),
    );
    if (choice == null || !mounted) return;
    switch (choice) {
      case 'gallery':
        _take(await picker.pickGallery(limit: room), messenger);
      case 'camera':
        final f = await picker.takePhoto();
        if (f != null) _take(<LocalFile>[f], messenger);
      case 'video':
        final f = await picker.takeVideo();
        if (f != null) _take(<LocalFile>[f], messenger);
      case 'round':
        final f = await picker.takeRoundVideo();
        if (f != null) _take(<LocalFile>[f], messenger);
      case 'file':
        _take(await picker.pickFiles(limit: room), messenger);
    }
  }

  // ── the voice ──────────────────────────────────────────────────────────────────────────────────────────────

  Future<void> _recStart({bool locked = false}) async {
    if (_rec != _Rec.idle) return;
    setState(() {
      _rec = _Rec.starting;
      _releasedEarly = false;
      _willCancel = false;
      _locked = locked;
      _paused = false;
      _panel = false;
    });
    final r = await _recorder.start();
    if (!mounted) return;
    if (r != RecordStart.started) {
      final tapped = _locked;
      setState(() {
        _rec = _Rec.idle;
        _locked = false;
      });
      if (r == RecordStart.granted) {
        // the system's window just took the finger away: a tap goes straight on, a hold asks to be pressed again
        if (tapped) {
          unawaited(_recStart(locked: true));
        } else {
          _toast(tr('appshell.chat.mic.granted'));
        }
        return;
      }
      _toast(tr(switch (r) { RecordStart.denied => 'appshell.chat.mic.denied', RecordStart.busy => 'chat.f.mic.busy', _ => 'chat.f.mic.unavailable' }));
      return;
    }
    _clock
      ..reset()
      ..start();
    _wave.clear();
    unawaited(_levelSub?.cancel());
    _levelSub = _recorder.levels.listen((level) {
      if (!mounted || _paused || _rec != _Rec.recording) return;
      _wave.add(level);
      if (_wave.length > _waveBars) _wave.removeAt(0);
      setState(() {});
    });
    _tick = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (!mounted) return;
      if (_clock.elapsed >= maxVoice) {
        unawaited(_lockedEnd(send: true));
        return;
      }
      setState(() {});
    });
    setState(() => _rec = _Rec.recording);
    // let go before the microphone was ready
    if (_releasedEarly) unawaited(_recFinish(send: !_willCancel));
  }

  /// Slid up while holding: the take is locked, the finger may let go.
  void _lock() {
    if (_rec == _Rec.recording && !_locked) setState(() => _locked = true);
  }

  Future<void> _pause() async {
    if (_rec != _Rec.recording || _paused) return;
    _clock.stop();
    setState(() => _paused = true);
    await _recorder.pause();
  }

  Future<void> _resume() async {
    if (_rec != _Rec.recording || !_paused) return;
    await _recorder.resume();
    if (!mounted) return;
    _clock.start();
    setState(() => _paused = false);
  }

  Future<void> _lockedEnd({required bool send}) async {
    _forceEnd = true;
    try {
      await _recFinish(send: send);
    } finally {
      _forceEnd = false;
      if (mounted) {
        setState(() {
          _locked = false;
          _paused = false;
        });
      }
    }
  }

  void _recMove(double dx) {
    // toward the text is toward the start of the line; away from it is the button's own side
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final toward = rtl ? dx : -dx;
    final will = toward > 90;
    if (will != _willCancel) setState(() => _willCancel = will);
  }

  Future<void> _recFinish({required bool send}) async {
    // a locked take is ended by its own buttons, never by a finger lifting
    if (_locked && _rec == _Rec.recording && !_forceEnd) return;
    if (_rec == _Rec.starting) {
      _releasedEarly = true;
      _willCancel = !send;
      return;
    }
    if (_rec != _Rec.recording) return;
    _tick?.cancel();
    unawaited(_levelSub?.cancel());
    _levelSub = null;
    _clock.stop();
    final ms = _clock.elapsedMilliseconds;
    setState(() => _rec = _Rec.idle);
    if (!send || ms < 800) {
      await _recorder.cancel();
      _toast(tr(send ? 'appshell.chat.rec.short' : 'tgvoice.cancelling'));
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
    unawaited(_levelSub?.cancel());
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
    // the composer is the site's: a strip on the page's surface under a hairline — the context and the tray above, then «+» at the start, the field
    // (☺ at its end) and the round mic — or send, or ✓ while editing — at the end
    return ColoredBox(
      color: c.surface,
      child: DecoratedBox(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: c.border))),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (ctx != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: _Plate(
                      radius: 16,
                      child: Container(
                        key: const Key('composer-context'),
                        decoration: BoxDecoration(border: BorderDirectional(start: BorderSide(color: c.accent, width: 3))),
                        padding: const EdgeInsetsDirectional.only(start: 10, end: 2),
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
                    ),
                  ),
                if (_files.isNotEmpty && !recording) Padding(padding: const EdgeInsets.only(bottom: 6), child: _Plate(radius: 16, child: _tray(c))),
                // as the site's: «+» at the start in a bordered circle, the field, and the accent circle at the end (the mic, or send)
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: <Widget>[
                  if (!_editing && !recording) ...<Widget>[
                    _attachButton(c),
                    const SizedBox(width: 6),
                  ],
                  Expanded(
                    child: Container(
                      key: const Key('composer-pill'),
                      constraints: const BoxConstraints(minHeight: _round),
                      decoration: BoxDecoration(color: c.surface, border: Border.all(color: c.border), borderRadius: BorderRadius.circular(16)),
                      child: recording
                          ? _recordingBar(c)
                          : Row(crossAxisAlignment: CrossAxisAlignment.end, children: <Widget>[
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
                                  style: TextStyle(fontSize: 16, color: c.fg),
                                  decoration: InputDecoration(
                                    hintText: tr('chatc.message'),
                                    hintStyle: TextStyle(fontSize: 16, color: c.fgMuted),
                                    isDense: true,
                                    filled: false,
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    contentPadding: const EdgeInsetsDirectional.fromSTEB(12, 12, 0, 12),
                                  ),
                                ),
                              ),
                              // the emoji panel the site's field has not: kept, at the field's end
                              PillIcon(
                                key: const Key('composer-emoji'),
                                icon: _panel ? Icons.keyboard_rounded : Icons.sentiment_satisfied_alt_rounded,
                                label: tr('appshell.chat.emoji_button'),
                                color: _panel ? c.accent : c.fgMuted,
                                size: _round - 2,
                                iconSize: 22,
                                onPressed: () {
                                  setState(() => _panel = !_panel);
                                  if (_panel) {
                                    _focus.unfocus();
                                  } else {
                                    _focus.requestFocus();
                                  }
                                },
                              ),
                            ]),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _locked && _rec != _Rec.idle ? _lockedSendButton() : (_canSend && !recording ? _sendButton(ctx) : (_editing || !widget.voiceNotes ? _sendButton(ctx) : _micButton(c))),
                ]),
                if (_panel && !recording)
                  Padding(padding: const EdgeInsets.only(top: 6), child: ClipRRect(borderRadius: BorderRadius.circular(16), child: EmojiPanel(onEmoji: _insert, onGif: (g) => widget.onGif?.call(g)))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The round size of the site's composer buttons (`h-11 w-11`).
  static const double _round = 44;

  /// «+» : the site's bordered circle at the start (it opens the menu of what can be added — here the attach sheet).
  Widget _attachButton(ZkColors c) => DecoratedBox(
        // the ring is drawn over the whole 44 target, so all of it taps
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: c.border)),
        child: PillIcon(key: const Key('composer-attach'), icon: Icons.add_rounded, label: tr('chatc.attach'), color: c.fg, size: _round, iconSize: 24, onPressed: _attach),
      );

  Widget _sendButton(ComposerContext? ctx) => RoundAccent(
        key: const Key('composer-send'),
        icon: ctx?.editing == true ? Icons.check_rounded : Icons.send_rounded,
        label: ctx?.editing == true ? tr('chatc.save') : tr('chatc.send'),
        size: _round,
        iconSize: 22,
        onPressed: _canSend ? _send : null,
      );

  /// The mic, as the site's mobile composer has it: a TAP starts a locked take with its own bin, pause and send; HOLDING records too — slide toward the text to
  /// throw it away (the button turns the danger colour), slide up to lock, let go to send.
  Widget _micButton(ZkColors c) => Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: <Widget>[
        _micGesture(c),
        // while the finger holds: the lock above it, and what it is to slide up to
        if (_rec == _Rec.recording && !_locked)
          PositionedDirectional(
            key: const Key('rec-lock-hint'),
            bottom: 76,
            child: Container(
              width: 40,
              height: 84,
              decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(20), border: Border.all(color: c.border)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: <Widget>[
                Icon(Icons.lock_outline_rounded, size: 20, color: c.fg),
                const SizedBox(height: 6),
                Icon(Icons.keyboard_arrow_up_rounded, size: 22, color: c.fgMuted),
              ]),
            ),
          ),
      ]);

  Widget _micGesture(ZkColors c) => GestureDetector(
        key: const Key('composer-mic'),
        onLongPressStart: (_) => unawaited(_recStart()),
        onLongPressMoveUpdate: (d) {
          _recMove(d.offsetFromOrigin.dx);
          if (d.offsetFromOrigin.dy < -70) _lock();
        },
        onLongPressEnd: (_) => unawaited(_recFinish(send: !_willCancel)),
        onLongPressCancel: () => unawaited(_recFinish(send: false)),
        child: RoundAccent(
          icon: Icons.mic_rounded,
          label: tr('chat.f.record'),
          size: _rec == _Rec.idle ? _round : 64,
          iconSize: _rec == _Rec.idle ? 24 : 30,
          danger: _willCancel,
          onPressed: () => unawaited(_recStart(locked: true)),
        ),
      );

  /// A locked take's round button at the end: it sends.
  Widget _lockedSendButton() => RoundAccent(
        key: const Key('rec-send'),
        icon: Icons.send_rounded,
        label: tr('chat.f.send_recording'),
        size: _round,
        iconSize: 22,
        onPressed: () => unawaited(_lockedEnd(send: true)),
      );

  Widget _recordingBar(ZkColors c) {
    final secs = _clock.elapsed.inSeconds;
    final time = '${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}';
    if (_locked) {
      return Container(
        key: const Key('recording-bar'),
        height: _round - 2,
        padding: const EdgeInsetsDirectional.only(start: 4, end: 8),
        child: Row(children: <Widget>[
          PillIcon(key: const Key('rec-cancel'), icon: Icons.delete_outline_rounded, label: tr('tgvoice.trash'), color: c.danger, size: _round - 4, iconSize: 22, onPressed: () => unawaited(_lockedEnd(send: false))),
          const SizedBox(width: 4),
          Icon(Icons.fiber_manual_record_rounded, size: 14, color: _paused ? c.fgMuted : c.danger),
          const SizedBox(width: 8),
          Text(time, key: const Key('recording-time'), style: TextStyle(fontSize: 16, color: c.fg, fontWeight: FontWeight.w600)),
          const SizedBox(width: 10),
          Expanded(child: _liveWave(c)),
          const SizedBox(width: 6),
          Flexible(child: Text(_paused ? tr('appshell.chat.rec.paused') : tr('chat.f.recording'), key: const Key('recording-state'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: c.fgMuted))),
          PillIcon(
            key: const Key('rec-pause'),
            icon: _paused ? Icons.mic_rounded : Icons.pause_rounded,
            label: tr(_paused ? 'tgvoice.resume' : 'tgvoice.pause'),
            color: c.accent,
            size: _round - 4,
            iconSize: 24,
            onPressed: () => unawaited(_paused ? _resume() : _pause()),
          ),
        ]),
      );
    }
    return Container(
      key: const Key('recording-bar'),
      height: _round - 2,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(children: <Widget>[
        Icon(Icons.fiber_manual_record_rounded, size: 14, color: c.danger),
        const SizedBox(width: 8),
        Text(time, key: const Key('recording-time'), style: TextStyle(fontSize: 16, color: c.fg, fontWeight: FontWeight.w600)),
        const SizedBox(width: 12),
        Expanded(flex: 3, child: _liveWave(c)),
        const SizedBox(width: 8),
        Flexible(flex: 2, child: Text(_willCancel ? tr('tgvoice.cancelling') : '${tr('tgvoice.slide_cancel')}  ·  ${tr('tgvoice.slide_lock')}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: _willCancel ? c.danger : c.fgMuted))),
      ]),
    );
  }

  /// The take's live wave: one bar per moment of the microphone's loudness, the newest at the end; flat while nothing is heard or the take is paused.
  Widget _liveWave(ZkColors c) => SizedBox(
        key: const Key('rec-wave'),
        height: 28,
        child: CustomPaint(painter: _WavePainter(List<int>.of(_wave), _paused ? c.fgMuted : c.accent), size: Size.infinite),
      );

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

/// How many bars the live wave keeps (the last six seconds at ten a second, thinned by the width it is drawn in).
const int _waveBars = 40;

class _WavePainter extends CustomPainter {
  const _WavePainter(this.levels, this.color);
  final List<int> levels;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 3.0;
    const w = 3.0;
    final fit = (size.width / (w + gap)).floor().clamp(1, _waveBars);
    final shown = levels.length > fit ? levels.sublist(levels.length - fit) : levels;
    final paint = Paint()..color = color..strokeCap = StrokeCap.round..strokeWidth = w;
    final mid = size.height / 2;
    // the newest at the START of the line in Arabic (the side the text begins), so the wave runs toward the time
    for (var i = 0; i < fit; i++) {
      final have = i < shown.length;
      final level = have ? shown[shown.length - 1 - i].clamp(0, 100) : 0;
      final h = 3.0 + (size.height - 3) * level / 100;
      final x = size.width - i * (w + gap) - w / 2;
      canvas.drawLine(Offset(x, mid - h / 2), Offset(x, mid + h / 2), paint..color = have ? color : color.withValues(alpha: 0.25));
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.levels.length != levels.length || old.color != color || (levels.isNotEmpty && old.levels.isNotEmpty && old.levels.last != levels.last);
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

/// The plate the context line and the tray of the composer stand on: the second surface with the border, flat.
class _Plate extends ConsumerWidget {
  const _Plate({required this.radius, required this.child});
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: c.surface1, border: Border.all(color: c.border), borderRadius: BorderRadius.circular(radius)),
      // the ink of the buttons inside draws on this, not under the plate
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

/// The site's round accent button (`bg-accent text-accent-fg`): send and the mic; the danger colour while a recording is about to be thrown away.
class RoundAccent extends ConsumerWidget {
  const RoundAccent({super.key, required this.icon, required this.label, required this.onPressed, this.size = 44, this.iconSize = 22, this.danger = false});
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final double size;
  final double iconSize;
  final bool danger;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final fill = danger ? c.danger : c.accent;
    final ink = danger ? c.dangerFg : c.accentFg;
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      excludeSemantics: true,
      onTap: onPressed,
      child: Opacity(
        opacity: onPressed == null ? 0.5 : 1,
        child: Material(
          color: fill,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onPressed,
            child: SizedBox.square(dimension: size, child: Center(child: Icon(icon, size: iconSize, color: ink))),
          ),
        ),
      ),
    );
  }
}
