import 'dart:async';

import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import 'dictation.dart';

/// The phone's own recognition (Android's `SpeechRecognizer` through the `speech_to_text` plugin) as one listening turn at a time. The first use asks for the
/// microphone at the moment of use, like the recorder. ⚠️ Android sends the sound to Google to recognise it.
class SystemSpeechEngine implements SpeechEngine {
  stt.SpeechToText? _stt;
  bool? _ready;
  void Function(DictationError? error)? _onEnd;
  DictationError? _lastError;

  Future<bool> _init() async {
    if (_ready != null) return _ready!;
    final s = stt.SpeechToText();
    try {
      _ready = await s.initialize(onError: _error, onStatus: _status);
    } catch (_) {
      _ready = false;
    }
    _stt = s;
    return _ready!;
  }

  DictationError? _classify(String code) {
    // the normal ends of a turn are not failures
    if (code == 'error_no_match' || code == 'error_speech_timeout' || code == 'error_aborted') return null;
    if (code == 'error_permission' || code == 'error_insufficient_permissions') return DictationError.denied;
    if (code == 'error_audio' || code == 'error_recognizer_busy' || code == 'error_busy' || code == 'error_client') return DictationError.busy;
    return DictationError.failed;
  }

  void _error(SpeechRecognitionError e) {
    _lastError = _classify(e.errorMsg);
  }

  void _status(String status) {
    if (status == 'done' || status == 'notListening') {
      final end = _onEnd;
      final error = _lastError;
      _lastError = null;
      _onEnd = null;
      end?.call(error);
    }
  }

  @override
  Future<bool> available() => _init();

  @override
  Future<bool> listen({required String localeId, required void Function(String words, bool isFinal) onWords, required void Function(DictationError? error) onEnd}) async {
    if (!await _init()) return false;
    final s = _stt!;
    _lastError = null;
    _onEnd = onEnd;
    try {
      await s.listen(
        onResult: (SpeechRecognitionResult r) => onWords(r.recognizedWords, r.finalResult),
        listenOptions: stt.SpeechListenOptions(
          localeId: localeId.replaceAll('-', '_'),
          partialResults: true,
          cancelOnError: true,
          listenMode: stt.ListenMode.dictation,
          pauseFor: const Duration(seconds: 8),
          listenFor: const Duration(minutes: 2),
        ),
      );
      return true;
    } catch (_) {
      _onEnd = null;
      return false;
    }
  }

  @override
  Future<void> abort() async {
    _onEnd = null;
    try {
      await _stt?.cancel();
    } catch (_) {
      // nothing was listening
    }
  }
}
