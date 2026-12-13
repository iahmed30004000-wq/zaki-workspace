/// The mute choices of a chat row's menu, counted from now: an hour, 8 hours, a day, a week, for good. «للأبد» is a date a hundred years away (the site's column holds a
/// date, never a flag). The site's list is `MUTE_PRESETS` in `src/lib/chat/row-preview.ts`; `tests/flutter-mute-presets.test.ts` fails when they differ.
library;

class MutePreset {
  const MutePreset(this.key, this.labelKey, this.duration);
  final String key;
  final String labelKey;
  final Duration duration;
}

const List<MutePreset> mutePresets = <MutePreset>[
  MutePreset('hour', 'chatps.mute.hour', Duration(hours: 1)),
  MutePreset('hours8', 'chatps.mute.hours8', Duration(hours: 8)),
  MutePreset('day', 'chatps.mute.day', Duration(hours: 24)),
  MutePreset('week', 'chatps.mute.week', Duration(days: 7)),
  MutePreset('forever', 'chatps.mute.forever', Duration(days: 36500)),
];

/// The moment a preset's mute ends, as the ISO time `PUT .../me` takes.
String mutedUntilOf(MutePreset p, DateTime now) => now.toUtc().add(p.duration).toIso8601String();
