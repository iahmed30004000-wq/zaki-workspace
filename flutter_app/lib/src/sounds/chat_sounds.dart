import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../chat/json.dart' show listOfStrings;
import '../auth/session.dart' show sessionProvider;
import '../chat/chat_models.dart';
import 'chime_rules.dart';
import 'sound_out.dart';
import 'sound_prefs.dart';
import 'sounds.g.dart';
import 'synth.dart';

/// THE CHAT'S SOUNDS — what the site plays (`src/lib/chat/sounds.ts` and `src/lib/chat/chime/*`), on the phone:
///  - a message of mine goes → the soft pop («sent»), at most once in 100 ms;
///  - a message arrives in the conversation that is OPEN → the person's chosen tone (twice for a mention) while the company's switch «نغمات الرسائل» is on, else the soft pop
///    (twice for a mention, 180 ms apart); a muted chat, my own message, a system line and a message sent «ابعت بدون صوت» make none;
///  - a message arrives in ANOTHER chat → the chosen tone, only while the company's switch is on, by [chimeFor] (muted, «الذكر بس», …), not oftener than once a second,
///    not for a message older than 30 s (a replay after a drop).
/// Everything is the person's own (this phone): the master switch «أصوات الدردشة» silences all of it. Nothing is told to the server, so the owner's silent reading is not touched.
class ChatSounds {
  ChatSounds(this.ref);

  final Ref ref;
  DateTime _now() => ref.read(soundClockProvider)();
  final Map<String, Uint8List> _cache = <String, Uint8List>{};
  final List<String> _handled = <String>[];
  DateTime? _lastChime;
  DateTime? _lastSent;

  /// The pop's volume (the site's `MESSAGE_FILE_VOLUME`).
  static const double popVolume = 0.6;

  /// The gap between the two pops of a mention, and the tick of a sent message's own limit.
  static const Duration mentionRepeat = Duration(milliseconds: 180);
  static const Duration sentGap = Duration(milliseconds: 100);

  SoundOut get _out => ref.read(soundOutProvider);
  SoundPrefs get _prefs => ref.read(soundPrefsProvider);

  /// The company's switch: the chosen tones sound in every chat.
  bool get tonesOn => ref.read(chatTonesOnProvider);

  Uint8List _wav(ChatTone tone, {required bool mention}) => _cache.putIfAbsent('${tone.id}:$mention', () => toneWav(tone, mention: mention));

  void _tone({required bool mention}) => unawaited(_out.playWav(_wav(toneOf(_prefs.tone), mention: mention), volume: _prefs.volume));

  /// A message of mine went.
  void sent() {
    if (!_prefs.enabled) return;
    final now = _now();
    if (_lastSent != null && now.difference(_lastSent!) < sentGap) return;
    _lastSent = now;
    unawaited(_out.playAsset('sounds/sent.mp3', volume: popVolume));
  }

  /// A message arrived in the open conversation.
  void arrival(ArrivalSound kind) {
    if (!_prefs.enabled) return;
    if (tonesOn) {
      if (chimeThrottled(_lastChime, _now())) return;
      _lastChime = _now();
      _tone(mention: kind == ArrivalSound.mention);
      return;
    }
    unawaited(_out.playAsset('sounds/received.mp3', volume: popVolume));
    if (kind == ArrivalSound.mention) Timer(mentionRepeat, () => unawaited(_out.playAsset('sounds/received.mp3', volume: popVolume)));
  }

  /// «جرّب الصوت»: the tone at this volume, whatever the last sound was (the gap is for messages, not for a person who is trying a tone).
  void preview({required String tone, required double volume, bool mention = false}) {
    if (volume <= 0) return;
    unawaited(_out.playWav(_wav(toneOf(tone), mention: mention), volume: volume));
  }

  /// One round of what the live line brought (`GET /api/chat/sync`): the rows whose summary changed and the messages that came with them. [open] are the conversations on
  /// screen; [meId] is this person. The first answer of a session is only «where is now» and is never passed here.
  void onSync({required List<ChatRow> rows, required List<Message> messages, required Set<String> open, required String meId, bool visible = true}) {
    final prefs = _prefs;
    if (!prefs.enabled) return;
    final byId = <String, Message>{for (final m in messages) m.id: m};
    for (final row in rows) {
      if (row.kind == 'SPACE') continue;
      final lastId = row.lastMessage?.id;
      final m = lastId == null ? null : byId[lastId];
      if (m == null || _handled.contains(m.id) || !isFresh(m.createdAt, _now())) continue;
      _handled.add(m.id);
      if (_handled.length > 60) _handled.removeAt(0);
      final mentions = listOfStrings(m.json, 'mentions');
      final mentionsMe = !m.mine && !m.deleted && isMentioned(mentions, meId);
      if (open.contains(row.id)) {
        final kind = arrivalSoundOf(mine: m.mine, system: m.isSystem, silent: m.silent, mentionsMe: mentionsMe, muted: row.muted);
        if (kind != null) arrival(kind);
        continue;
      }
      if (!tonesOn) continue;
      final kind = chimeFor(ChimeFacts(
        mine: m.mine,
        silent: m.silent,
        system: m.isSystem,
        deleted: m.deleted,
        convKind: row.kind,
        muted: row.muted,
        oversight: false,
        mentionsMe: mentionsMe,
        topicMode: prefs.topicMode(row.id),
      ));
      if (kind == null || !chimeGate(enabled: prefs.enabled, visible: visible, openHere: false)) continue;
      final now = _now();
      if (chimeThrottled(_lastChime, now)) continue;
      _lastChime = now;
      _tone(mention: kind == ChimeKind.mention);
    }
  }
}

/// The company's switch «نغمات الرسائل» as the session carries it (`GET /api/me` → `chatSounds`).
final chatTonesOnProvider = Provider<bool>((ref) => ref.watch(sessionProvider.select((s) => s.me?.chatSounds ?? false)));

/// The clock the sounds' gaps and the freshness of a message read (a test sets its own).
final soundClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final chatSoundsProvider = Provider<ChatSounds>((ref) => ChatSounds(ref));
