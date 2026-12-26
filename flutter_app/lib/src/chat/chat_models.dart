import 'json.dart';

/// THE CHAT AS THE SITE'S OWN v2 CHAT PRESENTS IT (src/server/chat/dto.ts; the routes under src/app/api/chat). Each model keeps the server's object whole
/// and reads typed fields from it: a field the server adds later survives the phone's cache untouched, one it leaves out has a default, and nothing here
/// ever throws on an unexpected shape.

class Attachment {
  const Attachment(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  /// IMAGE · VIDEO · AUDIO · FILE
  String get kind => strOr(json, 'kind', 'FILE');
  String get name => strOr(json, 'name');
  String get mime => strOr(json, 'mime');
  int get size => intOr(json, 'size');
  int? get width => intOrNull(json, 'width');
  int? get height => intOrNull(json, 'height');
  int? get durationMs => intOrNull(json, 'durationMs');
  String get url => strOr(json, 'url');

  /// A voice message's wave: bars of 0..100.
  List<int> get peaks => json['peaks'] is List ? <int>[for (final e in json['peaks'] as List) if (e is num) e.toInt()] : const <int>[];

  /// A round video message («رسالة فيديو دائرية»): drawn as a circle.
  bool get round => json['round'] == true;
  bool get isImage => kind == 'IMAGE' && mime.startsWith('image/');
  bool get isVideo => kind == 'VIDEO' && mime.startsWith('video/');
  bool get isGif => isImage && mime == 'image/gif';
}

class ReplyRef {
  const ReplyRef(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String? get preview => strOf(json, 'preview');
  String get authorName => strOr(json, 'authorName');
  bool get deleted => boolOf(json, 'deleted');
  String? get quote => strOf(json, 'quote');
}

class Reaction {
  const Reaction(this.json);
  final Map<String, dynamic> json;

  String get emoji => strOr(json, 'emoji');
  int get count => intOr(json, 'count');
  bool get mine => boolOf(json, 'mine');
}

/// The sender's idempotency key and the status of my own message in a private chat: sent · delivered · read.
class Message {
  Message(this.json) : createdAt = DateTime.tryParse(strOr(json, 'createdAt')) ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

  final Map<String, dynamic> json;
  final DateTime createdAt;

  String get id => strOr(json, 'id');
  /// TEXT · VOICE · SYSTEM · POLL · CARD · CHECKLIST (anything else is drawn as a plain message)
  String get kind => strOr(json, 'kind', 'TEXT');
  String? get body => strOf(json, 'body');
  bool get deleted => boolOf(json, 'deleted');
  bool get edited => boolOf(json, 'edited');
  bool get pinned => boolOf(json, 'pinned');

  /// «لازم ينقرأ»: the message carries the mark (the site sends who has read it; a message with none has no such key).
  bool get mustReadOn => json['mustRead'] is Map;
  bool get mine => boolOf(json, 'mine');
  String get authorId => strOr(json, 'authorId');
  String get authorName => strOr(json, 'authorName');
  String? get authorAvatar => strOf(json, 'authorAvatar');
  String? get clientId => strOf(json, 'clientId');
  String? get status => strOf(json, 'status');
  bool get silent => boolOf(json, 'silent');
  ReplyRef? get replyTo => mapOf(json, 'replyTo') == null ? null : ReplyRef(mapOf(json, 'replyTo')!);
  String? get forwardedFrom => mapOf(json, 'forwardedFrom') == null ? null : strOf(mapOf(json, 'forwardedFrom')!, 'name');
  List<Attachment> get attachments => listOfMaps(json, 'attachments').map(Attachment.new).toList(growable: false);
  List<Reaction> get reactions => listOfMaps(json, 'reactions').map(Reaction.new).toList(growable: false);

  /// «استطلاع» of a POLL message, and «قائمة مهام» of a CHECKLIST message, as this person sees them.
  Poll? get poll => mapOf(json, 'poll') == null ? null : Poll(mapOf(json, 'poll')!);
  Checklist? get checklist => mapOf(json, 'checklist') == null ? null : Checklist(mapOf(json, 'checklist')!);

  /// `{k, p}` of a system line (join, leave, pin, member_added ...): the screen writes the sentence.
  Map<String, dynamic> get _system => mapOf(json, 'system') ?? const <String, dynamic>{};
  String get systemKey => strOr(_system, 'k');
  Map<String, dynamic> get systemParams => mapOf(_system, 'p') ?? const <String, dynamic>{};

  bool get isSystem => kind == 'SYSTEM';

  Message copyWith(Map<String, dynamic> changes) => Message(<String, dynamic>{...json, ...changes});

  Map<String, dynamic> toJson() => json;
}

class Reader {
  const Reader(this.json);
  final Map<String, dynamic> json;
  String get userId => strOr(json, 'userId');
  String get name => strOr(json, 'name');
  String get messageId => strOr(json, 'messageId');
  String? get readAt => strOf(json, 'readAt');
  Reader copyWith(Map<String, dynamic> changes) => Reader(<String, dynamic>{...json, ...changes});
}

/// `GET .../messages?before|after|around=&limit=`: one window, oldest first.
class MessagesPage {
  MessagesPage(this.json);
  final Map<String, dynamic> json;

  late final List<Message> messages = listOfMaps(json, 'messages').map(Message.new).toList(growable: false);
  bool get hasOlder => boolOf(json, 'hasOlder');
  bool get hasNewer => boolOf(json, 'hasNewer');
  String? get firstUnreadId => strOf(json, 'firstUnreadId');
  List<Reader> get readers => listOfMaps(json, 'readers').map(Reader.new).toList(growable: false);
}

class RowLast {
  const RowLast(this.json);
  final Map<String, dynamic> json;
  String get id => strOr(json, 'id');
  String get authorName => strOr(json, 'authorName');
  /// null: a deleted message
  String? get preview => strOf(json, 'preview');
  String get kind => strOr(json, 'kind', 'TEXT');
  String get at => strOr(json, 'at');
  bool get mine => boolOf(json, 'mine');
  String? get status => strOf(json, 'status');
  DateTime? get time => DateTime.tryParse(at);
}

class RowSpace {
  const RowSpace(this.json);
  final Map<String, dynamic> json;
  String get id => strOr(json, 'id');
  String get name => strOr(json, 'name');
}

/// One row of the chat list: a private chat, a group, a whole space or one topic.
class ChatRow {
  const ChatRow(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  /// DM · GROUP · SPACE · TOPIC
  String get kind => strOr(json, 'kind', 'TOPIC');
  String get title => strOr(json, 'title');
  String? get emoji => strOf(json, 'emoji');
  String? get avatarUrl => strOf(json, 'avatarUrl');
  String? get peerId => strOf(json, 'peerId');
  bool get verified => boolOf(json, 'verified');
  RowSpace? get space => mapOf(json, 'space') == null ? null : RowSpace(mapOf(json, 'space')!);
  RowLast? get lastMessage => mapOf(json, 'lastMessage') == null ? null : RowLast(mapOf(json, 'lastMessage')!);
  int get unread => intOr(json, 'unread');
  int get mentionsUnread => intOr(json, 'mentionsUnread');
  bool get muted => boolOf(json, 'muted');
  bool get pinnedByMe => boolOf(json, 'pinnedByMe');
  bool get archivedByMe => boolOf(json, 'archivedByMe');
  bool get markedUnread => boolOf(json, 'markedUnread');
  bool get closed => boolOf(json, 'closed');
  bool get restricted => boolOf(json, 'restricted');
  bool get isPrivate => kind == 'DM' || kind == 'GROUP';
  bool get hasUnread => unread > 0 || markedUnread;

  ChatRow copyWith(Map<String, dynamic> changes) => ChatRow(<String, dynamic>{...json, ...changes});
}

class ChatList {
  const ChatList(this.json);
  final Map<String, dynamic> json;
  String get scope => strOr(json, 'scope', 'all');
  String? get spaceId => strOf(json, 'spaceId');
  List<ChatRow> get rows => listOfMaps(json, 'rows').map(ChatRow.new).toList(growable: false);
  bool get canOversee => boolOf(json, 'canOversee');
  /// the company's `chatPersonalState` switch: off, there is no pin / archive / mute of my own (absent: on)
  bool get personal => boolOf(json, 'personal', true);
}

/// What I may do in a conversation (`GET .../header` → `me`).
class ConversationMe {
  const ConversationMe(this.json);
  final Map<String, dynamic> json;
  bool get canPost => boolOf(json, 'canPost', true);
  bool get canModerate => boolOf(json, 'canModerate');

  /// May set a reminder for myself on a message (the company's «ذكّرني» switch; never in silent oversight) / mark a message «لازم ينقرأ». Absent: no.
  bool get canRemind => boolOf(json, 'canRemind');
  bool get canMustRead => boolOf(json, 'canMustRead');
  bool get muted => boolOf(json, 'muted');
  bool get canJoin => boolOf(json, 'canJoin');
  bool get oversight => boolOf(json, 'oversight');

  /// May start a call here (the calls row of the section grid); absent: yes, the server decides again.
  bool? get canCall => json['canCall'] is bool ? json['canCall'] as bool : null;
}

/// `GET /api/chat/conversations/[id]/header`: who, what, and what I may do here: no messages.
class ConversationHeader {
  ConversationHeader(this.json);
  final Map<String, dynamic> json;
  String get id => strOr(json, 'id');
  String get kind => strOr(json, 'kind');
  String get title => strOr(json, 'title');
  String? get emoji => strOf(json, 'emoji');
  String? get topicType => strOf(json, 'topicType');
  String? get postingPolicy => strOf(json, 'postingPolicy');
  bool get closed => boolOf(json, 'closed');
  bool get restricted => boolOf(json, 'restricted');
  int get memberCount => intOr(json, 'memberCount');
  String? get peerLastSeenAt => strOf(json, 'peerLastSeenAt');
  String? get peerAvatarUrl => mapOf(json, 'peer') == null ? null : strOf(mapOf(json, 'peer')!, 'avatarUrl');
  ConversationMe get me => ConversationMe(mapOf(json, 'me') ?? const <String, dynamic>{});
  List<PinnedRef> get pinnedMessages => listOfMaps(json, 'pinnedMessages').map(PinnedRef.new).toList(growable: false);

  /// The company's switches as the header carries them: off is `false`, absent is on.
  bool? get calls => json['calls'] is bool ? json['calls'] as bool : null;
  bool? get voiceNotes => json['voiceNotes'] is bool ? json['voiceNotes'] as bool : null;

  /// «نص مباشر أثناء التسجيل» (the company's switch `voiceLiveText`, off by default) and the company's transcription service for this person
  /// (`voiceTranscript`: the switch is on AND a speech-to-text service is set up). Absent: off.
  bool get voiceLiveText => json['voiceLiveText'] == true;
  bool get voiceTranscript => json['voiceTranscript'] == true;

  /// The call buttons stand in the header (the Kotlin app's rule): the company's calls are on, and I may call — in a topic only when the server says so.
  bool get callable {
    if (calls == false) return false;
    return kind == 'TOPIC' ? me.canCall == true : me.canCall != false;
  }
}

class ReadMark {
  const ReadMark(this.json);
  final Map<String, dynamic> json;
  String get conversationId => strOr(json, 'conversationId');
  String get userId => strOr(json, 'userId');
  String get at => strOr(json, 'lastReadAt');
}

class DeliveredMark {
  const DeliveredMark(this.json);
  final Map<String, dynamic> json;
  String get conversationId => strOr(json, 'conversationId');
  String get userId => strOr(json, 'userId');
  String get at => strOr(json, 'lastDeliveredAt');
}

/// `GET /api/chat/sync`: everything that changed after `cursor`, for this person. `reset`: reload; `more`: ask again at once.
class SyncAnswer {
  SyncAnswer(this.json);
  final Map<String, dynamic> json;
  String get cursor => strOr(json, 'cursor');
  bool get reset => boolOf(json, 'reset');
  bool get more => boolOf(json, 'more');
  late final List<Message> messages = listOfMaps(json, 'messages').map(Message.new).toList(growable: false);
  List<ReadMark> get reads => listOfMaps(json, 'reads').map(ReadMark.new).toList(growable: false);
  List<DeliveredMark> get delivered => listOfMaps(json, 'delivered').map(DeliveredMark.new).toList(growable: false);
  List<ChatRow> get rows => listOfMaps(json, 'rows').map(ChatRow.new).toList(growable: false);
  List<String> get removed => listOfStrings(json, 'removed');
  List<String> get hidden => listOfStrings(json, 'hidden');
}

/// One folder of the person's own (`GET /api/me/chat-prefs`).
class ChatFolder {
  const ChatFolder(this.json);
  final Map<String, dynamic> json;
  String get id => strOr(json, 'id');
  String get name => strOr(json, 'name');
  String? get emoji => strOf(json, 'emoji');
  Map<String, dynamic> get include => mapOf(json, 'include') ?? const <String, dynamic>{};
  Map<String, dynamic> get exclude => mapOf(json, 'exclude') ?? const <String, dynamic>{};
}

/// One of my GIFs: a kept one (`savedId`) or one I sent lately (`attachmentId`).
class Gif {
  const Gif(this.json);
  final Map<String, dynamic> json;
  String? get savedId => strOf(json, 'savedId');
  String? get attachmentId => strOf(json, 'attachmentId');
  String get name => strOr(json, 'name');
  String get url => strOr(json, 'url');
  int? get width => intOrNull(json, 'width');
  int? get height => intOrNull(json, 'height');
}

class GifList {
  GifList(this.json);
  final Map<String, dynamic> json;
  late final List<Gif> saved = listOfMaps(json, 'saved').map(Gif.new).toList(growable: false);
  late final List<Gif> recent = listOfMaps(json, 'recent').map(Gif.new).toList(growable: false);
  List<Gif> get all => <Gif>[...saved, ...recent];
}

/// One pinned message of a conversation (the bar on top): its id, who wrote it and a short preview.
class PinnedRef {
  const PinnedRef(this.json);
  final Map<String, dynamic> json;
  String get id => strOr(json, 'id');
  String get authorName => strOr(json, 'authorName');
  String? get preview => strOf(json, 'preview');
}

/// A place the person may write in, for the forward sheet (`GET /api/chat/forward-targets`).
class ForwardTarget {
  const ForwardTarget(this.json);
  final Map<String, dynamic> json;
  String get id => strOr(json, 'id');
  /// DM · GROUP · TOPIC
  String get kind => strOr(json, 'kind');
  String get title => strOr(json, 'title');
  String? get emoji => strOf(json, 'emoji');
  String? get avatarUrl => strOf(json, 'avatarUrl');
  String? get spaceName => strOf(json, 'spaceName');
  String? get lastAt => strOf(json, 'lastAt');
}

class ForwardTargets {
  ForwardTargets(this.json);
  final Map<String, dynamic> json;
  late final List<ForwardTarget> targets = listOfMaps(json, 'targets').map(ForwardTarget.new).toList(growable: false);
  List<String> get recents => listOfStrings(json, 'recents');

  /// My saved chat is offered when the company has it on; its id is null until it is first used.
  bool get hasSaved => mapOf(json, 'saved') != null;
  String? get savedId => mapOf(json, 'saved') == null ? null : strOf(mapOf(json, 'saved')!, 'id');
}

/// What a forward or a bulk delete did, target by target / message by message: the ones that worked and the ones that did not.
class BulkResult {
  const BulkResult({required this.ok, required this.total});
  final int ok;
  final int total;
  bool get all => ok == total;
  bool get none => ok == 0;
}

/// A colleague of the chat directory (`GET /api/chat/directory`): who a new chat can be with.
class DirectoryPerson {
  const DirectoryPerson(this.json);
  final Map<String, dynamic> json;
  String get userId => strOr(json, 'userId');
  Map<String, dynamic> get user => mapOf(json, 'user') ?? const <String, dynamic>{};
  String get name => strOr(user, 'name');
  String? get jobTitle => strOf(user, 'jobTitle');
  String? get avatarUrl => strOf(user, 'avatarUrl');
}

/// The forum view of one space (`GET /api/chat/spaces/{id}/topics`): its name and the topics the person reads, as chat rows.
class SpaceTopics {
  SpaceTopics(this.json);
  final Map<String, dynamic> json;
  Map<String, dynamic> get space => mapOf(json, 'space') ?? const <String, dynamic>{};
  String get name => strOr(space, 'name');
  String? get emoji => strOf(space, 'emoji');
  late final List<ChatRow> rows = listOfMaps(json, 'rows').map(ChatRow.new).toList(growable: false);
}

/// One chat of the search answer: a topic, a private chat or a whole space.
class ChatHit {
  const ChatHit(this.json);
  final Map<String, dynamic> json;
  String get id => strOr(json, 'id');
  /// TOPIC · DM · SPACE
  String get kind => strOr(json, 'kind');
  String get title => strOr(json, 'title');
  String? get emoji => strOf(json, 'emoji');
  String? get context => strOf(json, 'context');
}

/// One person of the search answer; [dmId] is the private chat already open with them.
class PersonHit {
  const PersonHit(this.json);
  final Map<String, dynamic> json;
  String get id => strOr(json, 'id');
  String get name => strOr(json, 'name');
  String? get avatarUrl => strOf(json, 'avatarUrl');
  String? get jobTitle => strOf(json, 'jobTitle');
  String? get dmId => strOf(json, 'dmId');
}

/// One message of the search answer: where it is, who wrote it, and the piece around the words.
class MessageHit {
  const MessageHit(this.json);
  final Map<String, dynamic> json;
  String get id => strOr(json, 'id');
  String get conversationId => strOr(json, 'conversationId');
  String get conversationTitle => strOr(json, 'conversationTitle');
  String get authorName => strOr(json, 'authorName');
  DateTime? get at => DateTime.tryParse(strOr(json, 'at'));
  String get snippet => strOr(json, 'snippet');
}

/// `GET /api/search?scope=chat&q=`: the chats, the people and the messages that carry the words.
class ChatSearchResult {
  ChatSearchResult(this.json);
  final Map<String, dynamic> json;
  late final List<ChatHit> chats = listOfMaps(json, 'chats').map(ChatHit.new).toList(growable: false);
  late final List<PersonHit> people = listOfMaps(json, 'people').map(PersonHit.new).toList(growable: false);
  late final List<MessageHit> messages = listOfMaps(json, 'messages').map(MessageHit.new).toList(growable: false);
  bool get isEmpty => chats.isEmpty && people.isEmpty && messages.isEmpty;
}

class PollOption {
  const PollOption(this.json);
  final Map<String, dynamic> json;
  String get id => strOr(json, 'id');
  String get text => strOr(json, 'text');
  int get count => intOr(json, 'count');
  int get percent => intOr(json, 'percent');
  bool get mine => boolOf(json, 'mine');
  /// A quiz: the right answer, there only once this person may know it.
  bool? get correct => json['correct'] is bool ? json['correct'] as bool : null;
}

/// The poll a POLL message carries (the site decides what this person may see and do; the phone draws it).
class Poll {
  const Poll(this.json);
  final Map<String, dynamic> json;
  bool get multiple => boolOf(json, 'multiple');
  bool get anonymous => boolOf(json, 'anonymous');
  bool get closed => boolOf(json, 'closed');
  int get voters => intOr(json, 'voters');
  bool get canVote => boolOf(json, 'canVote');
  bool get resultsHidden => boolOf(json, 'resultsHidden');
  bool get noRevote => boolOf(json, 'noRevote');
  List<PollOption> get options => listOfMaps(json, 'options').map(PollOption.new).toList(growable: false);
  List<String> get mine => <String>[for (final o in options) if (o.mine) o.id];
}

class ChecklistItem {
  const ChecklistItem(this.json);
  final Map<String, dynamic> json;
  String get id => strOr(json, 'id');
  String get text => strOr(json, 'text');
  bool get done => boolOf(json, 'done');
}

/// The checklist a CHECKLIST message carries (its title is the message body).
class Checklist {
  const Checklist(this.json);
  final Map<String, dynamic> json;
  List<ChecklistItem> get items => listOfMaps(json, 'items').map(ChecklistItem.new).toList(growable: false);
  int get done => intOr(json, 'done');
  int get total => intOr(json, 'total');
  bool get canTick => boolOf(json, 'canTick');
}
