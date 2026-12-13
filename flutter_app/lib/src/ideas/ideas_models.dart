import '../chat/json.dart';

/// «الأفكار» as the site's door answers it (`GET /api/ideas`): the ideas of the space the person is in. Ideas are the team's own: a partner is refused by the site.

const List<String> ideaStatuses = <String>['NEW', 'UNDER_REVIEW', 'ACCEPTED', 'REJECTED', 'PLANNING', 'LAUNCHED'];

/// The site's own steps (`TRANSITIONS` of src/server/services/ideas.ts): where an idea may go from [from]. The site checks again (and only managers move one).
List<String> nextIdeaStatuses(String from) => switch (from) {
      'NEW' => <String>['UNDER_REVIEW'],
      'UNDER_REVIEW' => <String>['PLANNING', 'REJECTED'],
      'PLANNING' => <String>['LAUNCHED', 'UNDER_REVIEW'],
      'REJECTED' => <String>['UNDER_REVIEW'],
      'ACCEPTED' => <String>['PLANNING', 'LAUNCHED'],
      _ => const <String>[],
    };

class Idea {
  Idea(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get title => strOr(json, 'title');
  String? get description => strOf(json, 'description');
  String get status => strOr(json, 'status', 'NEW');
  String? get taskId => strOf(json, 'taskId');
  String get creatorName => strOr(json, 'creatorName');
  int get votes => intOr(json, 'voteCount');
  bool get votedByMe => boolOf(json, 'votedByMe');
  bool get shared => boolOf(json, 'shared');
  String? get spaceName => strOf(json, 'spaceName');
  DateTime? get createdAt => DateTime.tryParse(strOr(json, 'createdAt'));

  Idea withVote(bool voted) => Idea(<String, dynamic>{...json, 'votedByMe': voted, 'voteCount': (votes + (voted ? 1 : -1)).clamp(0, 1 << 30)});
  Idea withStatus(String s) => Idea(<String, dynamic>{...json, 'status': s});
  Idea withShared(bool s) => Idea(<String, dynamic>{...json, 'shared': s});
}
