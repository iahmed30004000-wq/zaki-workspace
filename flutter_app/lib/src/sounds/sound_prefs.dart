import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';
import 'chime_rules.dart';
import 'sounds.g.dart';

/// WHAT THIS PHONE CHOOSES FOR THE CHAT'S SOUNDS — the site's `src/lib/chat/chime/prefs.ts` (`zk-chat-sound`) and the master switch «أصوات الدردشة» (`zk.chat.sounds`),
/// kept per device, never sent anywhere: which message tone, how loud, and which topics sound only for a mention. Only the exceptions of the topics are stored.
class SoundPrefs {
  const SoundPrefs({this.tone = defaultChatTone, this.volume = 0.5, this.topics = const <String, TopicSoundMode>{}, this.enabled = true, this.ring});

  /// The message tone's id.
  final String tone;

  /// 0…1, the master gain; quiet by default.
  final double volume;

  /// Conversation id → mode, exceptions only («الذكر بس»).
  final Map<String, TopicSoundMode> topics;

  /// «أصوات الدردشة»: on until the person turns it off.
  final bool enabled;

  /// The incoming ring's tone (`file` is the recorded one); null: «افتراضي», what this phone always rang (its own ringtone; the program's recorded one on Windows).
  final String? ring;

  TopicSoundMode topicMode(String conversationId) => topics[conversationId] ?? TopicSoundMode.all;

  SoundPrefs copyWith({String? tone, double? volume, Map<String, TopicSoundMode>? topics, bool? enabled, String? ring, bool clearRing = false}) =>
      SoundPrefs(tone: tone ?? this.tone, volume: volume ?? this.volume, topics: topics ?? this.topics, enabled: enabled ?? this.enabled, ring: clearRing ? null : (ring ?? this.ring));

  /// The prefs after one topic's choice: «كل الرسائل» forgets the topic; the oldest choices go when there are more than [maxTopicChoices].
  SoundPrefs withTopicMode(String conversationId, TopicSoundMode mode) {
    final next = <String, TopicSoundMode>{...topics}..remove(conversationId);
    if (mode == TopicSoundMode.mentions) next[conversationId] = mode;
    while (next.length > maxTopicChoices) {
      next.remove(next.keys.first);
    }
    return copyWith(topics: next);
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'tone': tone,
        'volume': volume,
        'topics': <String, String>{for (final e in topics.entries) if (e.value == TopicSoundMode.mentions) e.key: 'mentions'},
        'enabled': enabled,
        if (ring != null) 'ring': ring,
      };

  /// Read tolerantly, as the site does: whatever is missing or invalid keeps its default.
  factory SoundPrefs.parse(Object? raw) {
    if (raw is! Map) return const SoundPrefs();
    final tone = raw['tone'];
    final volume = raw['volume'];
    final topics = <String, TopicSoundMode>{};
    final t = raw['topics'];
    if (t is Map) {
      for (final e in t.entries) {
        if (e.key is String && (e.key as String).isNotEmpty && e.value == 'mentions') topics[e.key as String] = TopicSoundMode.mentions;
      }
    }
    final ring = raw['ring'];
    return SoundPrefs(
      tone: tone is String && chatTones.any((x) => x.id == tone) ? tone : defaultChatTone,
      volume: volume is num && volume.isFinite ? volume.toDouble().clamp(0.0, 1.0) : 0.5,
      topics: topics,
      enabled: raw['enabled'] != false,
      ring: ring is String && ringTones.contains(ring) ? ring : null,
    );
  }
}

/// The most topics kept (the oldest choice goes first): the key must not grow for ever.
const int maxTopicChoices = 200;

const String soundPrefsKey = 'device.sounds';

class SoundPrefsNotifier extends Notifier<SoundPrefs> {
  bool _touched = false;

  @override
  SoundPrefs build() {
    unawaited(_load());
    return const SoundPrefs();
  }

  Future<void> _load() async {
    final raw = await ref.read(kvStoreProvider).read(soundPrefsKey);
    // a choice made while the file was being read is newer than the file
    if (!ref.mounted || _touched) return;
    state = SoundPrefs.parse(raw);
  }

  void _keep(SoundPrefs next) {
    _touched = true;
    state = next;
    unawaited(ref.read(kvStoreProvider).write(soundPrefsKey, next.toJson()));
  }

  void setTone(String id) => _keep(state.copyWith(tone: id));
  void setVolume(double v) => _keep(state.copyWith(volume: v.clamp(0.0, 1.0)));
  void setEnabled(bool on) => _keep(state.copyWith(enabled: on));
  /// The incoming ring's tone; null goes back to «افتراضي».
  void setRing(String? id) => _keep(id == null ? state.copyWith(clearRing: true) : state.copyWith(ring: id));
  void setTopic(String conversationId, TopicSoundMode mode) => _keep(state.withTopicMode(conversationId, mode));
}

final soundPrefsProvider = NotifierProvider<SoundPrefsNotifier, SoundPrefs>(SoundPrefsNotifier.new);
