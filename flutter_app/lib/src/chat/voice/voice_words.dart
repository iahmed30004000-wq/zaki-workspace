import '../../net/api_result.dart';

/// «تيليجرام على التلفون»: what the phone's recording bar draws, as pure rules (the site's `src/lib/chat/v2/composer/tg-record.ts`).

/// «0:05,4»: minutes, seconds and the tenth (cut, never rounded up).
String formatRecordTime(int ms) {
  final safe = ms < 0 ? 0 : ms;
  final secs = safe ~/ 1000;
  final m = secs ~/ 60;
  final s = secs % 60;
  return '$m:${s.toString().padLeft(2, '0')},${(safe ~/ 100) % 10}';
}

/// How big the halo around the microphone is for a level of 0..100.
double levelScale(int level) => 1.12 + (level.clamp(0, 100) / 100) * 0.55;

/// The words of a take in the preview.
enum WordsKind { off, ask, busy, done, none, error }

class TakeWords {
  const TakeWords(this.kind, {this.text = '', this.key = ''});
  final WordsKind kind;
  final String text;

  /// The dictionary key of the failure (kind [WordsKind.error]).
  final String key;
}

/// What a refused transcription becomes: «off» (no service), «none» (nothing heard), a key of the dictionary, or the general failure — never the server's or the
/// service's own words.
TakeWords wordsOfFailure(ApiFailure f, bool Function(String key) hasWord) {
  final m = f.key;
  if (f.status == 404 || m == 'voiceTranscript.err_not_configured') return const TakeWords(WordsKind.off);
  if (m == 'voiceTranscript.err_empty') return const TakeWords(WordsKind.none);
  if (m != null && (m.startsWith('voiceTranscript.') || m.startsWith('tgvoice.')) && hasWord(m)) return TakeWords(WordsKind.error, key: m);
  return const TakeWords(WordsKind.error, key: 'voiceTranscript.err_failed');
}
