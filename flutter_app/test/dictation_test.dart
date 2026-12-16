import 'package:flutter_test/flutter_test.dart';
import 'package:zaki_workspace/src/chat/voice/dictation.dart';
import 'package:zaki_workspace/src/chat/voice/speech_langs.dart';
import 'package:zaki_workspace/src/chat/voice/voice_words.dart';
import 'package:zaki_workspace/src/net/api_result.dart';

import 'support/platform_fakes.dart';

/// The live words' engine, as the site's `createDictation` behaves (its tests, ported), and the pure rules around the recording bar.
void main() {
  group('the live words', () {
    test('listening writes what is heard: interim words, then the final ones; «finish» answers all of it', () async {
      final e = FakeSpeech();
      final d = Dictation(e);
      await d.start();
      expect(d.value.listening, isTrue);
      expect(e.log, <String>['listen:ar-JO']);
      e.hear('مرحبا');
      expect(d.value.text, 'مرحبا');
      e.hear('مرحبا كيفك', isFinal: true);
      expect(d.value.fin, 'مرحبا كيفك');
      expect(d.value.interim, '');
      e.hear('تمام');
      expect(d.value.text, 'مرحبا كيفك تمام');
      expect(await d.finish(), 'مرحبا كيفك تمام');
      expect(d.value.listening, isFalse);
    });

    test('the recognizer ends a turn after a pause: while the person still wants the words it listens again, keeping what was heard', () async {
      final e = FakeSpeech();
      final d = Dictation(e);
      await d.start();
      e.hear('أول جملة');
      e.endTurn();
      await Future<void>.delayed(Duration.zero);
      expect(e.log.where((l) => l.startsWith('listen')).length, 2);
      expect(d.value.fin, 'أول جملة');
      e.hear('تانية', isFinal: true);
      expect(d.value.text, 'أول جملة تانية');
    });

    test('a refusal is a word, never a crash: denied, busy, failed; and no recognizer is «unsupported»', () async {
      final e = FakeSpeech();
      final d = Dictation(e);
      await d.start();
      e.endTurn(DictationError.denied);
      expect(d.value.error, DictationError.denied);
      expect(d.value.listening, isFalse);
      final none = FakeSpeech()..ready = false;
      final d2 = Dictation(none);
      await d2.start();
      expect(d2.value.supported, isFalse);
      expect(d2.value.error, DictationError.unsupported);
    });

    test('«hold» stops listening and keeps the words; «resume» listens again after them; resume without a hold does nothing', () async {
      final e = FakeSpeech();
      final d = Dictation(e);
      await d.resume();
      expect(e.log, isEmpty);
      await d.start();
      e.hear('كلام', isFinal: true);
      await d.hold();
      expect(d.value.listening, isFalse);
      expect(d.value.text, 'كلام');
      await d.resume();
      expect(d.value.listening, isTrue);
      e.hear('كمان', isFinal: true);
      expect(d.value.text, 'كلام كمان');
    });

    test('the language: Arabic first; a language that is not listed is Arabic; changing it while listening listens again in it', () async {
      final e = FakeSpeech();
      final d = Dictation(e, lang: 'xx-XX');
      expect(d.value.lang, 'ar-JO');
      await d.start();
      await d.setLang('fr-FR');
      expect(e.log, <String>['listen:ar-JO', 'abort', 'listen:fr-FR']);
    });

    test('cancel forgets everything', () async {
      final e = FakeSpeech();
      final d = Dictation(e);
      await d.start();
      e.hear('كلام', isFinal: true);
      await d.cancel();
      expect(d.value.text, '');
      expect(d.value.listening, isFalse);
    });
  });

  group('the languages and the person\'s choices', () {
    test('Arabic is first and the default; «تلقائي» is the service\'s guess and Arabic for the live words', () {
      expect(speechLangs.first.code, 'ar-JO');
      expect(speechChoiceOf(null), 'ar-JO');
      expect(speechChoiceOf('auto'), 'auto');
      expect(speechChoiceOf('xx'), 'ar-JO');
      expect(serviceLangOf('fr-FR'), 'fr');
      expect(serviceLangOf('auto'), 'auto');
      expect(liveLangOf('auto'), 'ar-JO');
    });

    test('the stored section: live and preview are on unless stored false', () {
      final p = SpeechPrefs.of(<String, Object?>{'language': 'ar-SA', 'live': false});
      expect(p.language, 'ar-SA');
      expect(p.live, isFalse);
      expect(p.preview, isTrue);
      expect(SpeechPrefs.of(null).toJson(), <String, Object?>{'language': 'ar-JO', 'live': true, 'preview': true});
    });
  });

  group('the recording bar\'s pure rules', () {
    test('the time is «m:ss,t», cut and never rounded up', () {
      expect(formatRecordTime(0), '0:00,0');
      expect(formatRecordTime(5499), '0:05,4');
      expect(formatRecordTime(61900), '1:01,9');
    });

    test('the halo grows with the voice', () {
      expect(levelScale(0), lessThan(levelScale(100)));
      expect(levelScale(1000), levelScale(100));
    });

    test('a refused transcription becomes one of four words, never the server\'s', () {
      bool has(String k) => k.startsWith('voiceTranscript.') || k.startsWith('tgvoice.');
      expect(wordsOfFailure(failureOf(404, '{"message":"x"}'), has).kind, WordsKind.off);
      expect(wordsOfFailure(failureOf(422, '{"message":"voiceTranscript.err_empty"}'), has).kind, WordsKind.none);
      expect(wordsOfFailure(failureOf(503, '{"message":"voiceTranscript.err_down"}'), has).key, 'voiceTranscript.err_down');
      expect(wordsOfFailure(failureOf(500, '{"message":"boom: the provider said"}'), has).key, 'voiceTranscript.err_failed');
    });
  });
}
