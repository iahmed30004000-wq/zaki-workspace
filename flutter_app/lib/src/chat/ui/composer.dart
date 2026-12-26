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
import 'voice_bar.dart';
import '../voice/dictation.dart';
import '../voice/speech_langs.dart';
import '../voice/speech_state.dart';
import '../voice/voice_words.dart';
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
  const Composer({super.key, required this.onSend, required this.onTyping, this.onVoice, this.onGif, this.context, this.onCancelContext, this.initialText = '', this.voiceNotes = true, this.conversationId = '', this.liveText = false, this.transcribe = false});

  /// Called with the trimmed text and the files in the tray. In edit mode it is the new text of the message and no files.
  final void Function(String text, List<LocalFile> files) onSend;
  final void Function(LocalFile voice)? onVoice;

  /// The company's voice notes are on (the header's `voiceNotes`): the mic stands beside the field while it is empty.
  final bool voiceNotes;

  /// The conversation (the words of a paused take are asked of the site through its door), the company's switch `voiceLiveText` (the live words above the
  /// composer while a take is recorded) and the company's transcription service for this person (`voiceTranscript`: the words of a take before it is sent).
  final String conversationId;
  final bool liveText;
  final bool transcribe;
  final void Function(Gif gif)? onGif;
  final VoidCallback onTyping;
  final ComposerContext? context;
  final VoidCallback? onCancelContext;
  final String initialText;

  @override
  ConsumerState<Composer> createState() => ComposerState();
}

/// idle · starting (the microphone is being opened) · hold (a finger holds the mic) · locked (the take goes on without a finger: its own cancel, pause and send) ·
/// paused (what was said so far, to listen to, with its words) · cancelling (thrown away: the bin's lid is open, then the composer comes back).
enum _Voice { idle, starting, hold, locked, paused, cancelling }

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
  _Voice _voice = _Voice.idle;
  bool _releasedEarly = false;
  bool _willCancel = false;

  /// Where the holding finger is, from where it pressed (the circle and the hint follow it without a rebuild of the composer).
  final ValueNotifier<Offset> _drag = ValueNotifier<Offset>(Offset.zero);
  final Stopwatch _clock = Stopwatch();
  Timer? _tick;
  Timer? _cancelTimer;

  /// The last loudness of the microphone (0..100): the halo around the circle pulses with it.
  int _level = 0;
  StreamSubscription<int>? _levelSub;

  /// The take so far, while paused: to listen to and to write the words of.
  Recorded? _paused;

  /// The phone's live words (`voiceLiveText`), made when the first take needs them.
  Dictation? _dict;
  Dictation get _dictation => _dict ??= Dictation(ref.read(speechEngineProvider));
  bool get _liveHere => widget.liveText && ref.read(speechProvider).prefs.live;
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

  bool get _recording => _voice == _Voice.hold || _voice == _Voice.locked;

  Future<void> _recStart({required bool hold}) async {
    if (_voice != _Voice.idle) return;
    setState(() {
      _voice = _Voice.starting;
      _releasedEarly = false;
      _willCancel = false;
      _paused = null;
      _panel = false;
    });
    _drag.value = Offset.zero;
    final r = await _recorder.start();
    if (!mounted) return;
    if (r != RecordStart.started) {
      setState(() => _voice = _Voice.idle);
      if (r == RecordStart.granted) {
        // the system's window just took the finger away: a tap goes straight on, a hold asks to be pressed again
        if (!hold) {
          unawaited(_recStart(hold: false));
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
    _tick = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted) return;
      if (_clock.elapsed >= maxVoice) {
        unawaited(_sendTake());
        return;
      }
      setState(() {});
    });
    unawaited(_levelSub?.cancel());
    _levelSub = _recorder.levels.listen((level) {
      if (!mounted || !_recording) return;
      setState(() => _level = level);
    });
    setState(() => _voice = hold ? _Voice.hold : _Voice.locked);
    // the live words, where the company allows them and the person left them on
    if (_liveHere) {
      final lang = liveLangOf(ref.read(speechProvider).prefs.language);
      unawaited(_dictation.setLang(lang).then((_) => _dictation.start()));
    }
    // let go before the microphone was ready
    if (_releasedEarly && hold) unawaited(_holdEnd());
  }

  /// Slid up while holding: the take is locked, the finger may let go.
  void _lock() {
    if (_voice == _Voice.hold) setState(() => _voice = _Voice.locked);
  }

  void _holdMove(Offset from, double width) {
    _drag.value = from;
    // toward the text is to the left (the box is at the start, the circle at the end of the row)
    final toward = -from.dx;
    final will = toward > width * 0.4;
    if (will != _willCancel) setState(() => _willCancel = will);
    if (from.dy < -70) _lock();
  }

  /// The finger lifted: a take still held is sent, or thrown away when it was slid to the cancel; a take that was locked goes on by its own buttons.
  Future<void> _holdEnd() async {
    if (_voice == _Voice.starting) {
      _releasedEarly = true;
      return;
    }
    if (_voice != _Voice.hold) return;
    if (_willCancel) {
      await _discard();
    } else {
      await _sendTake();
    }
  }

  Future<void> _pause() async {
    if (_voice != _Voice.locked) return;
    _clock.stop();
    unawaited(_dict?.hold());
    final take = await _recorder.pause();
    if (!mounted) return;
    if (take == null) {
      // it could not be kept: the take goes on
      _clock.start();
      unawaited(_dict?.resume());
      _toast(tr('chat.f.mic.unavailable'));
      return;
    }
    setState(() {
      _paused = take;
      _voice = _Voice.paused;
    });
  }

  Future<void> _resume() async {
    if (_voice != _Voice.paused) return;
    unawaited(ref.read(audioPlaybackProvider).stop());
    final ok = await _recorder.resume();
    if (!mounted) return;
    if (!ok) {
      _toast(tr('chat.f.mic.unavailable'));
      return;
    }
    _clock.start();
    setState(() {
      _paused = null;
      _voice = _Voice.locked;
    });
    unawaited(_dict?.resume());
  }

  void _endTimers() {
    _tick?.cancel();
    _tick = null;
    unawaited(_levelSub?.cancel());
    _levelSub = null;
    _level = 0;
  }

  /// Sends the take: what was recorded goes up as one voice message (a take under 0.8 s is a slip of the finger).
  Future<void> _sendTake() async {
    if (_voice != _Voice.hold && _voice != _Voice.locked && _voice != _Voice.paused) return;
    _clock.stop();
    _endTimers();
    final ms = _clock.elapsedMilliseconds;
    setState(() {
      _voice = _Voice.idle;
      _paused = null;
    });
    unawaited(ref.read(audioPlaybackProvider).stop());
    unawaited(_dict?.cancel());
    if (ms < 800) {
      await _recorder.cancel();
      _toast(tr('appshell.chat.rec.short'));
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

  /// Throws the take away: the microphone closes AT ONCE; the bin's lid stays open a moment, then the composer comes back.
  Future<void> _discard() async {
    if (_voice == _Voice.idle || _voice == _Voice.cancelling) return;
    _clock.stop();
    _endTimers();
    unawaited(ref.read(audioPlaybackProvider).stop());
    unawaited(_dict?.cancel());
    setState(() {
      _voice = _Voice.cancelling;
      _paused = null;
    });
    await _recorder.cancel();
    _cancelTimer?.cancel();
    _cancelTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted && _voice == _Voice.cancelling) setState(() => _voice = _Voice.idle);
    });
  }

  /// «ابعت كنص»: the words heard so far go as a text message; the recording is thrown away.
  Future<void> _sendAsText() async {
    if (_voice != _Voice.locked) return;
    final text = (await _dictation.finish()).trim();
    _clock.stop();
    _endTimers();
    await _recorder.cancel();
    if (!mounted) return;
    setState(() => _voice = _Voice.idle);
    if (text.isEmpty) {
      _toast(tr('chatlive.empty'));
      return;
    }
    widget.onSend(text, const <LocalFile>[]);
  }

  /// The language picked on the recording bar: used at once and remembered on the account.
  void _setLang(String code) {
    unawaited(_dictation.setLang(code));
    final prefs = ref.read(speechProvider).prefs;
    unawaited(ref.read(speechProvider.notifier).change(prefs.copyWith(language: code)));
  }

  /// The speech settings open OVER the recording (leaving for the settings page would close the conversation and lose the take).
  Future<void> _speechSettings() => showZkSheet<void>(context: context, isScrollControlled: true, showDragHandle: true, builder: (_) => SpeechSheet(serviceReady: widget.transcribe, liveAllowed: widget.liveText));

  @override
  void dispose() {
    _endTimers();
    _cancelTimer?.cancel();
    _drag.dispose();
    _dict?.dispose();
    if (_voice != _Voice.idle) unawaited(_recorder.cancel());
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
    final recording = _voice != _Voice.idle;
    // the person's own «تحويل الكلام لنص» choices are read when the conversation opens, so the first take already knows its language
    if (widget.liveText || widget.transcribe) ref.watch(speechProvider);
    // the composer is the site's: a strip on the page's surface under a hairline — the context and the tray above, then «+» at the start, the field
    // (☺ at its end) and the round mic — or send, or ✓ while editing — at the end
    return ColoredBox(
      color: c.surface,
      child: DecoratedBox(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: c.border))),
        child: SafeArea(
          top: false,
          child: Padding(
            // while a take is recorded the big circle overflows its slot: the row keeps clear of the screen's edge
            padding: EdgeInsets.fromLTRB(recording ? 20 : 8, 8, recording ? 20 : 8, 8),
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
                // the live words above the recording (locked), or the words of a paused take
                if (_voice == _Voice.locked && _liveHere)
                  ValueListenableBuilder<DictationView>(
                    valueListenable: _dictation,
                    builder: (context, view, _) => view.supported
                        ? Padding(padding: const EdgeInsets.only(bottom: 6), child: LivePanel(view: view, onLang: _setLang, onSendText: _sendAsText, onSettings: _speechSettings))
                        : const SizedBox.shrink(),
                  ),
                if (_voice == _Voice.paused && _paused != null)
                  Padding(
                    padding: EdgeInsets.only(bottom: 6, right: _recorder.canContinue ? 56 : 0),
                    child: TakeWordsBox(conversationId: widget.conversationId, take: _paused!, transcribe: widget.transcribe),
                  ),
                // as the site's: «+» at the start in a bordered circle, the field, and the accent circle at the end (the mic, or send)
                // the site's phone composer is laid out left to right whatever the language of the words: the box at the start, the round button at the end
                Row(crossAxisAlignment: CrossAxisAlignment.end, textDirection: TextDirection.ltr, children: <Widget>[
                  Expanded(
                    child: Container(
                      key: const Key('composer-pill'),
                      constraints: const BoxConstraints(minHeight: _round),
                      decoration: BoxDecoration(color: c.surface, border: Border.all(color: c.border), borderRadius: BorderRadius.circular(16)),
                      child: recording ? _voicePill(c) : _textRow(c),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _slot(c, ctx),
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

  Widget _sendButton(ComposerContext? ctx) => RoundAccent(
        key: const Key('composer-send'),
        icon: ctx?.editing == true ? Icons.check_rounded : Icons.send_rounded,
        label: ctx?.editing == true ? tr('chatc.save') : tr('chatc.send'),
        size: _round,
        iconSize: 22,
        onPressed: _canSend ? _send : null,
      );

  Widget _textRow(ZkColors c) => Row(crossAxisAlignment: CrossAxisAlignment.end, textDirection: TextDirection.ltr, children: <Widget>[
        // as the site's phone composer: the emoji at the start of the box, the paperclip at its end (nothing to attach while a message is edited)
        PillIcon(
          key: const Key('composer-emoji'),
          icon: _panel ? Icons.keyboard_rounded : Icons.sentiment_satisfied_alt_rounded,
          label: tr('appshell.chat.emoji_button'),
          color: _panel ? c.accent : c.fgMuted,
          size: _round,
          iconSize: 24,
          onPressed: () {
            setState(() => _panel = !_panel);
            if (_panel) {
              _focus.unfocus();
            } else {
              _focus.requestFocus();
            }
          },
        ),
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
              contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
            ),
          ),
        ),
        if (!_editing) PillIcon(key: const Key('composer-attach'), icon: Icons.attach_file_rounded, label: tr('chatc.attach'), color: c.fgMuted, size: _round, iconSize: 24, onPressed: _attach),
      ]);

  /// What stands at the end of the row: send (text or files, or ✓ while editing), the mic, or — while a take is recorded — the big circle with its buttons.
  Widget _slot(ZkColors c, ComposerContext? ctx) {
    switch (_voice) {
      case _Voice.starting || _Voice.hold:
        return _micButton(c);
      case _Voice.locked:
        return _circleSlot(c, above: _roundButton(key: 'rec-pause', icon: Icons.pause_rounded, label: tr('tgvoice.pause'), onTap: _pause, c: c), onSend: _sendTake);
      case _Voice.paused:
        return _circleSlot(c, above: _recorder.canContinue ? _roundButton(key: 'take-resume', icon: Icons.mic_rounded, label: tr('tgvoice.resume'), onTap: _resume, c: c, color: c.accent) : null, onSend: _sendTake, big: false);
      case _Voice.cancelling:
        return const SizedBox(width: 46);
      case _Voice.idle:
        return _canSend ? _sendButton(ctx) : (_editing || !widget.voiceNotes ? _sendButton(ctx) : _micButton(c));
    }
  }

  /// The circle that sends, with a small round button above it (pause while recording, «go on» while paused).
  Widget _circleSlot(ZkColors c, {Widget? above, required VoidCallback onSend, bool big = true}) => SizedBox(
        width: 46,
        height: above == null ? 46 : 46 + 52,
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.bottomCenter, children: <Widget>[
          if (above != null) Positioned(top: 0, left: 3, child: above),
          Positioned(
            bottom: big ? -15 : 0,
            child: SizedBox(
              width: big ? 76 : 46,
              height: big ? 76 : 46,
              child: Stack(alignment: Alignment.center, children: <Widget>[
                if (big) Transform.scale(scale: levelScale(_level), child: Container(width: 76, height: 76, decoration: BoxDecoration(shape: BoxShape.circle, color: c.accent.withValues(alpha: 0.25)))),
                RoundAccent(key: const Key('rec-send'), icon: Icons.send_rounded, label: tr('chat.f.send_recording'), size: big ? 64 : 46, iconSize: big ? 30 : 22, onPressed: onSend),
              ]),
            ),
          ),
        ]),
      );

  Widget _roundButton({required String key, required IconData icon, required String label, required VoidCallback onTap, required ZkColors c, Color? color}) => Material(
        color: c.surface1,
        elevation: 2,
        shape: const CircleBorder(),
        child: PillIcon(key: Key(key), icon: icon, label: label, color: color ?? c.fgMuted, size: 40, iconSize: 22, onPressed: onTap),
      );

  /// The mic, as the site's phone composer has it: a TAP starts a locked take with its own pause and send; HOLDING records too — the mic grows into a big circle
  /// that pulses with the voice and follows the finger, the lock rises above it, slide up to lock, toward the text (40% of the width) to throw it away, let go to send.
  Widget _micButton(ZkColors c) {
    final holding = _voice == _Voice.hold || _voice == _Voice.starting;
    return SizedBox(
      width: 46,
      height: 46,
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: <Widget>[
        if (_voice == _Voice.hold) _lockPill(c),
        GestureDetector(
          key: const Key('composer-mic'),
          onLongPressStart: (_) => unawaited(_recStart(hold: true)),
          onLongPressMoveUpdate: (d) => _holdMove(d.offsetFromOrigin, MediaQuery.sizeOf(context).width),
          onLongPressEnd: (_) => unawaited(_holdEnd()),
          onLongPressCancel: () {
            if (_voice == _Voice.hold) unawaited(_holdEnd());
          },
          child: ValueListenableBuilder<Offset>(
            valueListenable: _drag,
            builder: (context, at, child) {
              if (!holding) return child!;
              final cancel = _voice == _Voice.hold ? ((-at.dx / (MediaQuery.sizeOf(context).width * 0.4)).clamp(0.0, 1.0)) : 0.0;
              final up = at.dy < 0 ? at.dy : 0.0;
              return Transform.translate(offset: Offset(at.dx, up * 0.3), child: Transform.scale(scale: 1 - cancel * 0.35, child: child));
            },
            child: OverflowBox(
              minWidth: 0,
              minHeight: 0,
              maxWidth: 80,
              maxHeight: 80,
              child: Stack(alignment: Alignment.center, children: <Widget>[
                if (_voice == _Voice.hold) Transform.scale(scale: levelScale(_level), child: Container(width: 76, height: 76, decoration: BoxDecoration(shape: BoxShape.circle, color: c.accent.withValues(alpha: 0.25)))),
                RoundAccent(
                  icon: Icons.mic_rounded,
                  label: tr('chat.f.record'),
                  size: holding ? 64 : _round,
                  iconSize: holding ? 30 : 24,
                  danger: _willCancel,
                  onPressed: () => unawaited(_recStart(hold: false)),
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  /// The lock that rises above the circle while the finger holds, and what it is for («اسحب لتثبيت التسجيل», beside it toward the middle of the screen).
  Widget _lockPill(ZkColors c) => Positioned(
        key: const Key('rec-lock-hint'),
        bottom: 78,
        right: 3,
        child: IgnorePointer(
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, textDirection: TextDirection.ltr, children: <Widget>[
            Container(
              margin: const EdgeInsets.only(bottom: 18),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(color: c.surface1, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.border)),
              child: Text(tr('tgvoice.slide_lock'), softWrap: false, style: TextStyle(fontSize: 12, color: c.fgMuted)),
            ),
            const SizedBox(width: 8),
            Container(
              width: 40,
              height: 68,
              decoration: BoxDecoration(color: c.surface1, borderRadius: BorderRadius.circular(20), border: Border.all(color: c.border)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: <Widget>[
                Icon(Icons.lock_outline_rounded, size: 20, color: c.fgMuted),
                const SizedBox(height: 4),
                Icon(Icons.keyboard_arrow_up_rounded, size: 20, color: c.fgMuted),
              ]),
            ),
          ]),
        ),
      );

  /// What replaces the text row while a take is recorded, paused or thrown away.
  Widget _voicePill(ZkColors c) {
    switch (_voice) {
      case _Voice.paused:
        return Container(
          key: const Key('recording-bar'),
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.only(left: 4, right: 6),
          child: Row(textDirection: TextDirection.ltr, children: <Widget>[
            PillIcon(key: const Key('take-trash'), icon: Icons.delete_outline_rounded, label: tr('tgvoice.trash'), color: c.fgMuted, size: 44, iconSize: 24, onPressed: _discard),
            Expanded(child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: PreviewPlayer(take: _paused!))),
          ]),
        );
      case _Voice.cancelling:
        return Container(
          key: const Key('recording-bar'),
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.only(left: 4, right: 12),
          child: Row(textDirection: TextDirection.ltr, children: <Widget>[
            SizedBox(width: 44, height: 44, child: Icon(Icons.delete_sweep_rounded, key: const Key('bin-open'), size: 24, color: c.accent)),
            Expanded(child: Text(tr('tgvoice.cancelling'), style: TextStyle(fontSize: 14, color: c.fgMuted))),
          ]),
        );
      default:
        final hold = _voice != _Voice.locked;
        return Container(
          key: const Key('recording-bar'),
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.only(left: 16),
          child: Row(textDirection: TextDirection.ltr, children: <Widget>[
            Container(width: 10, height: 10, decoration: BoxDecoration(shape: BoxShape.circle, color: (_clock.elapsedMilliseconds ~/ 500).isEven ? c.danger : c.danger.withValues(alpha: 0.35))),
            const SizedBox(width: 8),
            SizedBox(width: 64, child: Text(formatRecordTime(_clock.elapsedMilliseconds), key: const Key('recording-time'), textDirection: TextDirection.ltr, style: TextStyle(fontSize: 14, color: c.fg, fontFeatures: const <FontFeature>[FontFeature.tabularFigures()]))),
            Expanded(
              child: Center(
                child: hold
                    ? ValueListenableBuilder<Offset>(
                        valueListenable: _drag,
                        builder: (context, at, _) {
                          final cancel = (-at.dx / (MediaQuery.sizeOf(context).width * 0.4)).clamp(0.0, 1.0);
                          return Opacity(opacity: 1 - cancel, child: Transform.translate(offset: Offset(at.dx * 0.6, 0), child: Text(tr('tgvoice.slide_cancel'), key: const Key('slide-cancel'), softWrap: false, style: TextStyle(fontSize: 14, color: c.fgMuted))));
                        },
                      )
                    : TextButton(key: const Key('rec-cancel'), onPressed: _discard, child: Text(tr('tgvoice.cancel'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.accent))),
              ),
            ),
          ]),
        );
    }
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
