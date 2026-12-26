import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../net/api_result.dart';
import '../../theme/palettes.g.dart' show ZkColors;
import '../../theme/zk_theme.dart';
import '../chat_state.dart' show chatRepositoryProvider;
import '../platform.dart';
import '../voice/dictation.dart';
import '../voice/speech_langs.dart';
import '../voice/speech_state.dart';
import '../voice/voice_words.dart';
import '../../work/ui/work_widgets.dart' show toast;
import '../waveform.dart';

/// The pieces of the phone's recording bar, as the site's `tg-record-bar.tsx` draws them: the live words above (a gear for the speech settings, the language
/// chip with its list, «ابعت كنص», the words — «عم أسمع…»), the words of a paused take, the player that previews it, and the speech settings. The composer holds
/// the state; these only draw it.

/// The live words panel: shown while a take is locked (never under the finger) when the company's switch is on and the phone can recognise speech.
class LivePanel extends ConsumerStatefulWidget {
  const LivePanel({super.key, required this.view, required this.onLang, required this.onSendText, required this.onSettings});

  final DictationView view;
  final void Function(String code) onLang;
  final VoidCallback onSendText;
  final VoidCallback onSettings;

  @override
  ConsumerState<LivePanel> createState() => _LivePanelState();
}

class _LivePanelState extends ConsumerState<LivePanel> {
  bool _menu = false;

  String _status(DictationView v) => switch (v.error) {
        DictationError.denied => tr('chatlive.err_denied'),
        DictationError.busy => tr('chatlive.err_busy'),
        DictationError.failed || DictationError.unsupported => tr('chatlive.err_failed'),
        null => v.listening ? tr('chatlive.listening') : tr('chatlive.idle'),
      };

  Widget _menuBox(ZkColors c, DictationView v) => Align(
        alignment: Alignment.centerLeft,
        child: Container(
          key: const Key('live-lang-menu'),
          constraints: const BoxConstraints(maxHeight: 256, maxWidth: 224),
          decoration: BoxDecoration(color: c.surface1, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.border)),
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.symmetric(vertical: 4), children: <Widget>[
            for (final l in speechLangs)
              InkWell(
                key: Key('lang-${l.code}'),
                onTap: () {
                  setState(() => _menu = false);
                  widget.onLang(l.code);
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(children: <Widget>[
                      Expanded(child: Text(tr(l.labelKey), style: TextStyle(fontSize: 14, color: c.fg))),
                      if (l.code == v.lang) Icon(Icons.check_rounded, size: 18, color: c.accent),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    final v = widget.view;
    final chosen = speechLangs.firstWhere((l) => l.code == v.lang, orElse: () => speechLangs.first);
    final problem = v.error != null;
    // the end side is left free for the pause button above the circle
    return Padding(
      key: const Key('live-text'),
      padding: const EdgeInsets.only(right: 56),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
        if (_menu) _menuBox(c, v),
        if (_menu) const SizedBox(height: 6),
        Row(textDirection: TextDirection.ltr, children: <Widget>[
          _Chip(
            key: const Key('live-settings'),
            c: c,
            round: true,
            semantic: tr('tgvoice.settings'),
            onTap: widget.onSettings,
            child: Icon(Icons.settings_outlined, size: 20, color: c.fgMuted),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: _Chip(
            key: const Key('live-lang'),
            c: c,
            semantic: tr('tgvoice.lang_chip', <String, Object?>{'lang': tr(chosen.labelKey)}),
            onTap: () => setState(() => _menu = !_menu),
            child: Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.ltr, children: <Widget>[
              Icon(Icons.language_rounded, size: 18, color: c.fgMuted),
              const SizedBox(width: 6),
              Flexible(child: Text(tr(chosen.labelKey), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fg))),
              const SizedBox(width: 4),
              Icon(_menu ? Icons.keyboard_arrow_down_rounded : Icons.keyboard_arrow_up_rounded, size: 18, color: c.fgMuted),
            ]),
          ),
          ),
          ),
          const SizedBox(width: 8),
          _Chip(
            key: const Key('live-send-text'),
            c: c,
            semantic: tr('chatlive.send_text'),
            onTap: v.text.isEmpty ? null : widget.onSendText,
            child: Text(tr('chatlive.send_text'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: v.text.isEmpty ? c.fgMuted : c.accent)),
          ),
        ]),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(color: c.surface1, borderRadius: BorderRadius.circular(24), border: Border.all(color: c.accent.withValues(alpha: 0.6), width: 2)),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 24, maxHeight: 96),
            child: SingleChildScrollView(
              reverse: true,
              child: Text(v.text.isEmpty ? tr('tgvoice.listening') : v.text, key: const Key('live-words'), style: TextStyle(fontSize: 14, height: 1.4, color: v.text.isEmpty ? c.fgMuted : c.fg)),
            ),
          ),
        ),
        if (problem) Padding(padding: const EdgeInsets.only(top: 4), child: Text(_status(v), key: const Key('live-problem'), style: TextStyle(fontSize: 12, color: c.fgMuted))),
      ]),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({super.key, required this.c, required this.child, required this.onTap, required this.semantic, this.round = false});
  final ZkColors c;
  final Widget child;
  final VoidCallback? onTap;
  final String semantic;
  final bool round;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: onTap != null,
        label: semantic,
        excludeSemantics: true,
        onTap: onTap,
        child: Material(
          color: c.surface1,
          elevation: 1,
          shape: round ? const CircleBorder() : const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(constraints: BoxConstraints(minHeight: 44, minWidth: round ? 44 : 0), child: Padding(padding: EdgeInsets.symmetric(horizontal: round ? 0 : 14), child: Center(widthFactor: 1, child: child))),
          ),
        ),
      );
}

/// The words of a paused take, above the preview: being written, written, nothing heard, no service, a failure to try again, or a button to ask.
class TakeWordsView extends ConsumerWidget {
  const TakeWordsView({super.key, required this.words, required this.onAsk});
  final TakeWords words;
  final VoidCallback onAsk;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final plain = switch (words.kind) { WordsKind.busy => 'tgvoice.transcript_busy', WordsKind.none => 'tgvoice.transcript_none', WordsKind.off => 'tgvoice.transcript_off', _ => null };
    return Container(
      key: Key('take-words-${words.kind.name}'),
      width: double.infinity,
      decoration: BoxDecoration(color: c.surface1, borderRadius: BorderRadius.circular(24), border: Border.all(color: c.border)),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: switch (words.kind) {
        WordsKind.done => ConstrainedBox(constraints: const BoxConstraints(maxHeight: 128), child: SingleChildScrollView(child: Text(words.text, key: const Key('take-words-text'), style: TextStyle(fontSize: 14, height: 1.4, color: c.fg)))),
        WordsKind.error => Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: <Widget>[
            Text(tr(words.key), style: TextStyle(fontSize: 14, color: c.danger)),
            TextButton(key: const Key('take-retry'), onPressed: onAsk, child: Text(tr('tgvoice.transcript_retry'), style: TextStyle(fontWeight: FontWeight.w700, color: c.accent))),
          ]),
        WordsKind.ask => InkWell(key: const Key('take-ask'), onTap: onAsk, child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 32), child: Align(alignment: AlignmentDirectional.centerStart, child: Text(tr('tgvoice.transcript_ask'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.accent))))),
        _ => Text(tr(plain!), style: TextStyle(fontSize: 14, color: c.fgMuted)),
      },
    );
  }
}

/// The words of one take: asked by themselves where the person left that on, else on the button; a take that changes or goes drops the request.
class TakeWordsBox extends ConsumerStatefulWidget {
  const TakeWordsBox({super.key, required this.conversationId, required this.take, required this.transcribe});
  final String conversationId;
  final Recorded take;

  /// The company's transcription service is there for this person (the header's `voiceTranscript`).
  final bool transcribe;

  @override
  ConsumerState<TakeWordsBox> createState() => _TakeWordsBoxState();
}

class _TakeWordsBoxState extends ConsumerState<TakeWordsBox> {
  TakeWords _words = const TakeWords(WordsKind.ask);
  int _turn = 0;

  @override
  void initState() {
    super.initState();
    _words = TakeWords(widget.transcribe ? WordsKind.ask : WordsKind.off);
    // by themselves, where the person left the preview's words on (and their choices were read: until then nothing is sent for them)
    final s = ref.read(speechProvider);
    if (widget.transcribe && s.ready && s.prefs.preview) unawaited(Future<void>.microtask(_ask));
  }

  @override
  void didUpdateWidget(TakeWordsBox old) {
    super.didUpdateWidget(old);
    if (old.take.path != widget.take.path) {
      _turn++;
      setState(() => _words = TakeWords(widget.transcribe ? WordsKind.ask : WordsKind.off));
      final s = ref.read(speechProvider);
      if (widget.transcribe && s.ready && s.prefs.preview) unawaited(_ask());
    }
  }

  @override
  void dispose() {
    _turn++;
    super.dispose();
  }

  Future<void> _ask() async {
    final turn = ++_turn;
    setState(() => _words = const TakeWords(WordsKind.busy));
    final language = serviceLangOf(ref.read(speechProvider).prefs.language);
    final r = await ref.read(chatRepositoryProvider).transcribeTake(widget.conversationId, path: widget.take.path, language: language);
    if (!mounted || turn != _turn) return;
    setState(() {
      _words = switch (r) {
        Ok(:final value) => value.trim().isEmpty ? const TakeWords(WordsKind.none) : TakeWords(WordsKind.done, text: value),
        Err(:final failure) => wordsOfFailure(failure, hasWord),
      };
    });
  }

  @override
  Widget build(BuildContext context) => TakeWordsView(words: _words, onAsk: _ask);
}

/// The pill of the preview: listen, the waveform filling as it plays, the length. Its own playback: a take that was not sent is no note of the conversation.
class PreviewPlayer extends ConsumerStatefulWidget {
  const PreviewPlayer({super.key, required this.take});
  final Recorded take;

  @override
  ConsumerState<PreviewPlayer> createState() => _PreviewPlayerState();
}

class _PreviewPlayerState extends ConsumerState<PreviewPlayer> {
  late final AudioPlayback _audio = ref.read(audioPlaybackProvider);
  StreamSubscription<PlayState>? _state;
  StreamSubscription<Duration>? _pos;
  StreamSubscription<void>? _done;
  bool _playing = false;
  double _at = 0;

  @override
  void initState() {
    super.initState();
    _state = _audio.state.listen((s) {
      if (!mounted || _audio.current != widget.take.path && s == PlayState.playing) return;
      setState(() => _playing = s == PlayState.playing && _audio.current == widget.take.path);
    });
    _pos = _audio.position.listen((d) {
      if (!mounted || _audio.current != widget.take.path) return;
      final total = widget.take.durationMs;
      setState(() => _at = total > 0 ? (d.inMilliseconds / total).clamp(0.0, 1.0) : 0);
    });
    _done = _audio.completed.listen((_) {
      if (!mounted) return;
      setState(() {
        _playing = false;
        _at = 0;
      });
    });
  }

  @override
  void didUpdateWidget(PreviewPlayer old) {
    super.didUpdateWidget(old);
    if (old.take.path != widget.take.path) {
      unawaited(_audio.stop());
      setState(() {
        _playing = false;
        _at = 0;
      });
    }
  }

  @override
  void dispose() {
    _state?.cancel();
    _pos?.cancel();
    _done?.cancel();
    if (_audio.current == widget.take.path) unawaited(_audio.stop());
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_playing) {
      await _audio.pause();
    } else {
      await _audio.play(widget.take.path);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    const bars = 36;
    final heights = barsFor(widget.take.peaks, bars);
    return Container(
      key: const Key('take-player'),
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(22)),
      child: Row(textDirection: TextDirection.ltr, children: <Widget>[
        Semantics(
          button: true,
          label: tr(_playing ? 'tgvoice.preview_pause' : 'tgvoice.preview_play'),
          excludeSemantics: true,
          onTap: _toggle,
          child: InkResponse(
            key: const Key('take-play'),
            onTap: _toggle,
            radius: 22,
            child: Container(width: 36, height: 36, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: c.accentFg.withValues(alpha: 0.2)), child: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 20, color: c.accentFg)),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: SizedBox(
            height: 28,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: <Widget>[
                for (var i = 0; i < heights.length; i++)
                  Expanded(
                    child: Align(
                      child: Container(
                        width: 3,
                        height: 28 * (heights[i].clamp(12, 100)) / 100,
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(2), color: i / bars < _at ? c.accentFg : c.accentFg.withValues(alpha: 0.5)),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: Text(formatDuration(widget.take.durationMs), textDirection: TextDirection.ltr, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.accentFg, fontFeatures: const <FontFeature>[FontFeature.tabularFigures()]))),
      ]),
    );
  }
}

/// «تحويل الكلام لنص»: the person's own choices (the live words, the preview's words, the language), opened over the recording so the take is never lost.
class SpeechSheet extends ConsumerWidget {
  const SpeechSheet({super.key, required this.serviceReady, required this.liveAllowed});

  /// The company's transcription service is set up and its switch is on.
  final bool serviceReady;

  /// The company's switch `voiceLiveText`.
  final bool liveAllowed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final speech = ref.watch(speechProvider).prefs;
    Future<void> set(SpeechPrefs next) async {
      final ok = await ref.read(speechProvider.notifier).change(next);
      if (!ok && context.mounted) toast(context, tr('tgvoice.set.save_failed'));
    }

    Widget group(String title, {String? hint, required List<Widget> children}) => Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
            Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.fgMuted)),
            if (hint != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(hint, style: TextStyle(fontSize: 12, height: 1.4, color: c.fgMuted))),
            const SizedBox(height: 4),
            ...children,
          ]),
        );
    return SafeArea(
      child: SingleChildScrollView(
        key: const Key('speech-sheet'),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
          Text(tr('settingsMe.s.speech'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: c.fg)),
          Text(tr('settingsMe.s.speech.hint'), style: TextStyle(fontSize: 13, color: c.fgMuted)),
          group(tr('tgvoice.set.recording_title'), children: <Widget>[
            SwitchListTile(
              key: const Key('speech-live'),
              contentPadding: EdgeInsets.zero,
              title: Text(tr('tgvoice.set.live_title')),
              subtitle: Text(liveAllowed ? tr('tgvoice.set.live_hint') : tr('tgvoice.set.live_company_off')),
              value: liveAllowed && speech.live,
              onChanged: liveAllowed ? (v) => set(speech.copyWith(live: v)) : null,
            ),
            SwitchListTile(
              key: const Key('speech-preview'),
              contentPadding: EdgeInsets.zero,
              title: Text(tr('tgvoice.set.preview_title')),
              subtitle: Text(tr('tgvoice.set.preview_hint')),
              value: speech.preview,
              onChanged: (v) => set(speech.copyWith(preview: v)),
            ),
            if (liveAllowed)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(12), border: Border.all(color: c.warn.withValues(alpha: 0.5))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                  Text('⚠️ ${tr('tgvoice.set.live_warn_app')}', style: TextStyle(fontSize: 13, height: 1.4, color: c.fg)),
                  const SizedBox(height: 4),
                  Text('🔧 ${tr('tgvoice.set.live_fix')}', style: TextStyle(fontSize: 13, height: 1.4, color: c.fgMuted)),
                ]),
              ),
          ]),
          group(tr('tgvoice.set.lang_title'), hint: tr('tgvoice.set.lang_hint'), children: <Widget>[
            for (final l in <({String code, String label})>[for (final l in speechLangs) (code: l.code, label: tr(l.labelKey)), (code: speechAuto, label: tr('tgvoice.lang_auto'))])
              InkWell(
                key: Key('speech-lang-${l.code}'),
                onTap: () => set(speech.copyWith(language: l.code)),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(children: <Widget>[
                    Expanded(child: Text(l.label, style: TextStyle(fontSize: 15, color: c.fg))),
                    Icon(Icons.check_rounded, size: 20, color: speech.language == l.code ? c.accent : Colors.transparent),
                  ]),
                ),
              ),
          ]),
          group(tr('tgvoice.set.service_title'), children: <Widget>[
            Text(tr(serviceReady ? 'tgvoice.set.service_on' : 'tgvoice.set.service_off'), key: Key('speech-service-${serviceReady ? 'ready' : 'off'}'), style: TextStyle(fontSize: 14, color: c.fg)),
          ]),
        ]),
      ),
    );
  }
}
