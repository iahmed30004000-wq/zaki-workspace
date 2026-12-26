import 'dart:async' show unawaited;

import 'package:flutter/foundation.dart';

import 'speech_langs.dart';

/// «نص مباشر أثناء التسجيل» (the company's switch `voiceLiveText`, off by default): while a voice note is recorded, the phone's own speech recognition writes what
/// is said above the composer, in the language the person picks, and «ابعت كنص» sends those words as a message instead of the voice. The port of the site's
/// `createDictation` (`src/lib/chat/dictation.ts`): the same states, the same words, the same rules.
///
/// ⚠️ The recognition is the phone's: Android sends the sound to Google to recognise it, so the words leave the company (the switch says so). The engine here is
/// pure: it takes a [SpeechEngine], so it runs in a test without a phone. The recognizer ends a turn by itself after a pause: while the person still wants the
/// words, it is started again; a refusal (no permission, the microphone taken) is an error word, never a crash, and the recording itself goes on.
const int dictationMaxChars = 4000;

enum DictationError { unsupported, denied, busy, failed }

/// The words to show or send: what is final, then what is still interim, one space between, trimmed and capped.
String dictationText(String fin, String interim) {
  final text = <String>[fin.trim(), interim.trim()].where((s) => s.isNotEmpty).join(' ');
  return text.length > dictationMaxChars ? text.substring(0, dictationMaxChars) : text;
}

/// One listening turn of the phone's recognizer.
abstract class SpeechEngine {
  /// Is there a recognizer on this phone, and may the app use it (asks for the permission at the moment of use)?
  Future<bool> available();

  /// Starts one turn in [localeId] (`ar-JO`). [onWords] says what was heard in this turn so far (cumulative), [isFinal] when the turn closed those words;
  /// [onEnd] when the turn is over, with an error name when it failed (the normal ends — no speech, no match — come as null).
  Future<bool> listen({required String localeId, required void Function(String words, bool isFinal) onWords, required void Function(DictationError? error) onEnd});

  /// Closes the turn and forgets it (no more calls to the listeners).
  Future<void> abort();
}

@immutable
class DictationView {
  const DictationView({this.supported = true, this.listening = false, this.fin = '', this.interim = '', this.lang = defaultSpeechLang, this.error});
  final bool supported;
  final bool listening;

  /// What the recognition is sure of so far / still working on.
  final String fin;
  final String interim;
  final String lang;
  final DictationError? error;

  String get text => dictationText(fin, interim);

  DictationView copyWith({bool? supported, bool? listening, String? fin, String? interim, String? lang, Object? error = _keep}) => DictationView(
        supported: supported ?? this.supported,
        listening: listening ?? this.listening,
        fin: fin ?? this.fin,
        interim: interim ?? this.interim,
        lang: lang ?? this.lang,
        error: identical(error, _keep) ? this.error : error as DictationError?,
      );
}

const Object _keep = Object();

class Dictation extends ValueNotifier<DictationView> {
  Dictation(this._engine, {String lang = defaultSpeechLang}) : super(DictationView(lang: liveLangOf(lang)));
  final SpeechEngine _engine;
  bool _wanted = false;
  bool _held = false;
  int _turn = 0;

  bool _disposed = false;

  void _set(DictationView next) {
    if (!_disposed) value = next;
  }

  @override
  void dispose() {
    _disposed = true;
    _turn++;
    super.dispose();
  }

  /// Starts listening (a second call while listening does nothing).
  Future<void> start() async {
    if (value.listening || _wanted) return;
    _held = false;
    _wanted = true;
    _set(value.copyWith(fin: '', interim: '', error: null));
    await _open();
  }

  Future<void> _open() async {
    final turn = ++_turn;
    final ok = await _engine.available();
    if (turn != _turn || !_wanted) return;
    if (!ok) {
      _wanted = false;
      _set(value.copyWith(supported: false, listening: false, error: DictationError.unsupported));
      return;
    }
    final started = await _engine.listen(
      localeId: value.lang,
      onWords: (words, isFinal) {
        if (turn != _turn) return;
        if (isFinal) {
          _set(value.copyWith(fin: '${value.fin} $words'.trim(), interim: '', error: null));
        } else {
          _set(value.copyWith(interim: words.trim(), error: null));
        }
      },
      onEnd: (error) {
        if (turn != _turn) return;
        if (error != null) {
          _wanted = false;
          _set(value.copyWith(listening: false, error: error));
          return;
        }
        // the recognizer ends a turn after a pause: the person still wants the words, so it listens again
        if (_wanted) {
          // what was heard but not closed is kept as heard
          if (value.interim.isNotEmpty) _set(value.copyWith(fin: '${value.fin} ${value.interim}'.trim(), interim: ''));
          unawaited(_open());
          return;
        }
        _set(value.copyWith(listening: false));
      },
    );
    if (turn != _turn) return;
    if (!started) {
      _wanted = false;
      _set(value.copyWith(listening: false, error: DictationError.failed));
    } else {
      _set(value.copyWith(listening: true, error: null));
    }
  }

  /// Stops, and answers every word that was heard (final and interim).
  Future<String> finish() async {
    final text = value.text;
    _held = false;
    await _close();
    _set(value.copyWith(listening: false));
    return text;
  }

  /// Stops and forgets everything.
  Future<void> cancel() async {
    _held = false;
    await _close();
    _set(DictationView(supported: value.supported, lang: value.lang));
  }

  /// The recording is paused: stops listening and keeps the words.
  Future<void> hold() async {
    if (!_wanted && !value.listening) return;
    _held = true;
    await _close();
    _set(value.copyWith(listening: false, interim: '', fin: value.text));
  }

  /// The recording goes on: listens again after the words [hold] kept (without a [hold] before it, nothing).
  Future<void> resume() async {
    if (!_held) return;
    _held = false;
    _wanted = true;
    await _open();
  }

  /// The language of the words from now on (a language that is not listed is Arabic). While listening, the turn restarts in it.
  Future<void> setLang(String code) async {
    final lang = liveLangOf(code);
    if (lang == value.lang) return;
    final was = _wanted;
    if (was) await _close();
    _set(value.copyWith(lang: lang));
    if (was) {
      _wanted = true;
      await _open();
    }
  }

  Future<void> _close() async {
    _wanted = false;
    _turn++;
    try {
      await _engine.abort();
    } catch (_) {
      // already stopped
    }
  }
}
