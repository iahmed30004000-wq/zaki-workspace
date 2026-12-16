import 'dart:math' as math;

import 'call_models.dart';

/// The site's call rules (src/lib/calls/session.ts) as the Kotlin app keeps them (CallRules.kt). Pure.
abstract final class CallRules {
  /// LiveKit's reasons that are an END, not a network drop: the person left, sat down on another device, was removed, or the room closed.
  static const Set<String> finalReasons = <String>{'CLIENT_INITIATED', 'DUPLICATE_IDENTITY', 'PARTICIPANT_REMOVED', 'ROOM_DELETED', 'ROOM_CLOSED'};

  /// A drop the call rejoins quietly after (the site's `isDrop`): anything not final, and no reason at all.
  static bool isDrop(String? reason) => reason == null || !finalReasons.contains(reason);

  /// The site's `MAX_REJOINS`.
  static const int maxRejoins = 6;

  /// The site's `rejoinDelayMs`: attempt 1 waits 1 s, then 2 s, 4 s, 8 s, at most 15 s.
  static Duration rejoinDelay(int attempt) => Duration(milliseconds: math.min(15000, 1000 << (attempt - 1).clamp(0, 10)));

  /// The words of the end (the site's `endKeyOf`): a key of the dictionary.
  static String endKey(CallDetail? detail, {required bool removed}) {
    if (removed) return 'calls.removed_me';
    // the caller's own words for how it went (the site tells the starter of a private call)
    final ring = detail?.startedByMe == true ? detail?.ring : null;
    if (ring == 'busy' || ring == 'noAnswer' || ring == 'offline') return ringKey(ring)!;
    return switch (detail?.endedHow) {
      'declined' => 'calls.declined',
      'missed' => 'calls.no_answer',
      _ => 'calls.ended',
    };
  }

  /// The caller's word under the name for the site's `ring` (null: nothing to say). A key of the dictionary.
  static String? ringKey(String? ring) => switch (ring) {
        'calling' => 'appshell.call.st_calling',
        'ringing' => 'appshell.call.st_ringing',
        'busy' => 'appshell.call.st_busy',
        'noAnswer' => 'appshell.call.st_noanswer',
        'offline' => 'appshell.call.st_offline',
        _ => null,
      };

  /// The ring still goes out: a tone is heard.
  static bool ringGoesOut(String? ring) => ring == 'calling' || ring == 'ringing';

  /// The microphone opens at once only in a private chat or for whoever started the call (the site's `micOnAtJoin`); in a group the others join
  /// muted and open it themselves.
  static bool micOnAtJoin(CallDetail detail) => detail.kind == 'DM' || detail.startedByMe;

  /// LiveKit's reason as the server names it: the Dart SDK's `clientInitiated` is the protocol's `CLIENT_INITIATED`.
  static String reasonName(String dartName) => dartName.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]}').toUpperCase();
}
