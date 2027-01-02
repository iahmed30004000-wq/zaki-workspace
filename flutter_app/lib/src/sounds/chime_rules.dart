// WHO HEARS WHAT, as plain functions — the site's `src/lib/chat/chime/decide.ts`, rule for rule. A message in any conversation the person reads makes a short tone on this
// phone unless: it is the person's own, a system line, a deleted one, or sent «ابعت بدون صوت»; the chat is muted for them (a mention included: a mute that rings is not a
// mute); they only watch it in silent oversight; or it is in a topic they put on «الذكر بس» and does not mention them. Every private message sounds.

/// What a topic sounds for: «كل الرسائل» (`all`) or «الذكر بس» (`mentions`).
enum TopicSoundMode { all, mentions }

/// `plain`: one tone; `mention`: the same tone twice; null: silence.
enum ChimeKind { plain, mention }

class ChimeFacts {
  const ChimeFacts({
    required this.mine,
    required this.silent,
    required this.system,
    required this.deleted,
    required this.convKind,
    required this.muted,
    required this.oversight,
    required this.mentionsMe,
    required this.topicMode,
  });
  final bool mine;
  final bool silent;
  final bool system;
  final bool deleted;

  /// The conversation's kind (DM · GROUP · TOPIC).
  final String convKind;
  final bool muted;
  final bool oversight;
  final bool mentionsMe;
  final TopicSoundMode topicMode;
}

ChimeKind? chimeFor(ChimeFacts f) {
  if (f.mine || f.system || f.deleted || f.silent) return null;
  if (f.muted || f.oversight) return null;
  if (f.convKind != 'DM' && f.topicMode == TopicSoundMode.mentions && !f.mentionsMe) return null;
  return f.mentionsMe ? ChimeKind.mention : ChimeKind.plain;
}

/// Does the PAGE allow a sound now? Not with the master switch off; not while the app is away (the push has its own sound: two sounds for one message would be noise);
/// not for the conversation that is open and on screen (it makes its own arrival sound).
bool chimeGate({required bool enabled, required bool visible, required bool openHere}) => enabled && visible && !openHere;

/// A message older than this makes no sound: it came in a replay after a reconnect, not live.
const Duration chimeFresh = Duration(seconds: 30);

bool isFresh(DateTime createdAt, DateTime now) => now.difference(createdAt) <= chimeFresh;

/// Two chimes are never played closer than this (Web K and Web A: one second).
const Duration chimeGap = Duration(seconds: 1);

bool chimeThrottled(DateTime? lastPlayedAt, DateTime now) => lastPlayedAt != null && now.difference(lastPlayedAt) < chimeGap;

/// The site's `MENTION_ALL_ID`: «@الكل».
const String mentionAllId = '*';

/// Does a message's `mentions` reach this person: by name, or by «@الكل»?
bool isMentioned(List<String> mentions, String userId) => mentions.contains(userId) || mentions.contains(mentionAllId);

/// Which sound a message that arrives in the conversation that is OPEN makes (the site's `soundOfArrival`): none for my own, a system line and a message sent «بدون صوت»
/// (a mention included); «mention» when it names me, else «received». A muted chat that is open makes none either.
enum ArrivalSound { received, mention }

ArrivalSound? arrivalSoundOf({required bool mine, required bool system, required bool silent, required bool mentionsMe, required bool muted}) {
  if (muted || mine || system || silent) return null;
  return mentionsMe ? ArrivalSound.mention : ArrivalSound.received;
}
