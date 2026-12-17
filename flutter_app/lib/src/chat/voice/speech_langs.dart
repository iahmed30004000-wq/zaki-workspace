/// «تحويل الكلام لنص» — the languages and the person's choices (`User.chatPrefs.speech`), as the site's `src/lib/chat/speech-langs.ts`.
///
/// Two things listen, and they take a language differently: the company's transcription service (the words of a recording before it is sent) takes a short
/// code («ar») or guesses it («تلقائي»); the phone's own recognition (the live words while recording, the switch `voiceLiveText`) takes a full code («ar-JO»)
/// and cannot guess, so «تلقائي» means Arabic there. Arabic is first and the default. Each language is a code and a key of the dictionary.
class SpeechLang {
  const SpeechLang(this.code, this.labelKey);
  final String code;
  final String labelKey;
}

const List<SpeechLang> speechLangs = <SpeechLang>[
  SpeechLang('ar-JO', 'chatlive.lang_ar_jo'),
  SpeechLang('ar-SA', 'chatlive.lang_ar_sa'),
  SpeechLang('ar-EG', 'chatlive.lang_ar_eg'),
  SpeechLang('en-US', 'chatlive.lang_en_us'),
  SpeechLang('ru-RU', 'tgvoice.lang_ru'),
  SpeechLang('uk-UA', 'tgvoice.lang_uk'),
  SpeechLang('es-ES', 'tgvoice.lang_es'),
  SpeechLang('it-IT', 'tgvoice.lang_it'),
  SpeechLang('pt-PT', 'tgvoice.lang_pt'),
  SpeechLang('id-ID', 'tgvoice.lang_id'),
  SpeechLang('uz-UZ', 'tgvoice.lang_uz'),
  SpeechLang('fa-IR', 'tgvoice.lang_fa'),
  SpeechLang('km-KH', 'tgvoice.lang_km'),
  SpeechLang('fr-FR', 'tgvoice.lang_fr'),
  SpeechLang('tr-TR', 'tgvoice.lang_tr'),
  SpeechLang('de-DE', 'tgvoice.lang_de'),
];

const String speechAuto = 'auto';
const String defaultSpeechLang = 'ar-JO';

bool _listed(Object? code) => code is String && speechLangs.any((l) => l.code == code);

/// The person's stored choice, or Arabic.
String speechChoiceOf(Object? value) => value == speechAuto || _listed(value) ? value! as String : defaultSpeechLang;

/// The language of the live words: the choice when it is a language, else Arabic.
String liveLangOf(Object? value) => _listed(value) ? value! as String : defaultSpeechLang;

/// What the transcription service is told: the short code, or «auto» (it guesses).
String serviceLangOf(Object? value) {
  final choice = speechChoiceOf(value);
  return choice == speechAuto ? speechAuto : choice.substring(0, choice.indexOf('-'));
}

/// The person's choices: the language, the live words while recording (the company's switch must be on too), and whether a recording's words are written by
/// themselves in the preview.
class SpeechPrefs {
  const SpeechPrefs({this.language = defaultSpeechLang, this.live = true, this.preview = true});
  final String language;
  final bool live;
  final bool preview;

  SpeechPrefs copyWith({String? language, bool? live, bool? preview}) => SpeechPrefs(language: language ?? this.language, live: live ?? this.live, preview: preview ?? this.preview);

  /// `prefs.speech` as the site keeps it (anything missing is the default; «live» and «preview» are on unless stored `false`).
  static SpeechPrefs of(Object? section) {
    final m = section is Map ? section : const <Object?, Object?>{};
    return SpeechPrefs(language: speechChoiceOf(m['language']), live: m['live'] != false, preview: m['preview'] != false);
  }

  Map<String, Object?> toJson() => <String, Object?>{'language': language, 'live': live, 'preview': preview};
}
