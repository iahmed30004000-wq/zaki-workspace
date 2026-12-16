import '../chat/json.dart';

/// One person in the room as the site lists them (`GET /api/calls/[id]` → `people`): only the people the calls server says are in it.
class CallPerson {
  const CallPerson(this.json);
  final Map<String, dynamic> json;
  String get userId => strOr(json, 'userId');
  String get name => strOr(json, 'name');
  String? get avatarUrl => strOf(json, 'avatarUrl');
  bool get canMute => boolOf(json, 'canMute');
  bool get canRemove => boolOf(json, 'canRemove');
}

/// `GET /api/calls/[id]`: what the call is, where it stands and what I may do in it. Nothing about the sound or the picture.
class CallDetail {
  const CallDetail(this.json);
  final Map<String, dynamic> json;
  String get id => strOr(json, 'id');
  String? get title => strOf(json, 'title');
  String? get conversationId => strOf(json, 'conversationId');

  /// A topic's title (null in a private chat: the screen names the person instead).
  String? get conversationTitle => strOf(json, 'conversationTitle');
  bool get video => boolOf(json, 'video');

  /// DM · GROUP · TOPIC · MEETING
  String get kind => strOr(json, 'kind', 'DM');
  bool get startedByMe => boolOf(json, 'startedByMe');

  /// declined · missed · answered · null while it runs (a private call only)
  String? get endedHow => strOf(json, 'endedHow');
  String? get endedAt => strOf(json, 'endedAt');
  bool get ended => endedAt != null;

  /// WHAT THE CALLER SEES under the name (the site tells the STARTER of a private call only): `calling` · `ringing` · `busy` · `noAnswer` · `offline` · `answered`.
  /// Null for everybody else and for every other kind of call.
  String? get ring => strOf(json, 'ring');

  /// How long a private call rings: the company's own number (the site's `callTimings`), 30 s when the site does not say.
  int get ringSeconds {
    final v = json['ringSeconds'];
    return v is int && v >= 5 && v <= 600 ? v : 30;
  }

  /// I really got into this call, on any device: a ring of it on this phone is over (the site's `ringIsOver`).
  bool get answered => boolOf(json, 'answered');
  String get startedByName => strOr(mapOf(json, 'startedBy') ?? const <String, dynamic>{}, 'name');
  String? get startedByAvatar => strOf(mapOf(json, 'startedBy') ?? const <String, dynamic>{}, 'avatarUrl');
  List<CallPerson> get people => listOfMaps(json, 'people').map(CallPerson.new).toList(growable: false);

  /// «إنهاء للكل»: the host of a group or a topic.
  bool get canEnd => boolOf(mapOf(json, 'can') ?? const <String, dynamic>{}, 'end');
}

/// `POST /api/calls/[id]/token`: the calls server's address and a two-minute pass for this person and this call.
class CallPass {
  const CallPass(this.json);
  final Map<String, dynamic> json;
  String get url => strOr(json, 'url');
  String get token => strOr(json, 'token');
  bool get usable => url.isNotEmpty && token.isNotEmpty;
}
