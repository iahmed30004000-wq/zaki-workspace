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

/// The text record of a call (`GET /api/calls/[id]/minutes` → `recording`): is the TEXT being written (never any sound), may I change it (the owner),
/// and for how many days the lines are kept.
class CallRecording {
  const CallRecording({required this.on, required this.canSet, required this.days});
  final bool on;
  final bool canSet;
  final int days;

  /// Null when the site did not send one (a company with the switch off): nothing is drawn for it.
  static CallRecording? of(Map<String, dynamic> json) {
    final r = mapOf(json, 'recording');
    if (r == null) return null;
    final days = r['days'];
    return CallRecording(on: boolOf(r, 'on'), canSet: boolOf(r, 'canSet'), days: days is int && days > 0 ? days : 30);
  }
}

/// A task the minutes propose: it waits for the owner's approval; nothing was done.
class MinutesTask {
  const MinutesTask(this.title, this.who);
  final String title;
  final String? who;
}

/// The minutes of a call, written AFTER it from its written lines: the summary, the decisions and the proposed tasks.
class CallMinutes {
  const CallMinutes({required this.state, required this.summary, required this.decisions, required this.tasks});

  /// pending · done · empty · failed · null (no minutes for this call, or I may not read them)
  final String? state;
  final String summary;
  final List<String> decisions;
  final List<MinutesTask> tasks;

  bool get hasBody => summary.isNotEmpty || decisions.isNotEmpty || tasks.isNotEmpty;

  static CallMinutes of(Map<String, dynamic> json) {
    final m = mapOf(json, 'minutes');
    return CallMinutes(
      state: strOf(json, 'state'),
      summary: m == null ? '' : strOr(m, 'summary'),
      decisions: m == null ? const <String>[] : <String>[for (final d in (m['decisions'] is List ? m['decisions'] as List : const <Object?>[])) if (d is String && d.isNotEmpty) d],
      tasks: m == null ? const <MinutesTask>[] : <MinutesTask>[for (final t in listOfMaps(m, 'tasks')) if (strOr(t, 'title').isNotEmpty) MinutesTask(strOr(t, 'title'), strOf(t, 'who'))],
    );
  }
}
