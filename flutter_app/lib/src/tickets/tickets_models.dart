import '../chat/json.dart';

/// «تذاكري» and one ticket, as the site's doors answer them (`GET /api/tickets/mine`, `GET /api/tickets/[id]/detail`). The customer's own number is deliberately not read:
/// the phone shows what the work needs and nothing more.

const List<String> ticketStatuses = <String>['OPEN', 'IN_PROGRESS', 'RESOLVED', 'CLOSED'];

/// The site's `canTransition` (src/server/services/tickets.ts): where a ticket may go from [from]. The site checks again; this only keeps the menu honest.
List<String> nextStatuses(String from) => switch (from) {
      'OPEN' => <String>['IN_PROGRESS', 'RESOLVED', 'CLOSED'],
      'IN_PROGRESS' => <String>['RESOLVED', 'CLOSED', 'OPEN'],
      'RESOLVED' => <String>['CLOSED', 'IN_PROGRESS'],
      _ => <String>['OPEN'],
    };

class TicketRow {
  TicketRow(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  int get number => intOr(json, 'number');
  String get title => strOr(json, 'title');
  String get status => strOr(json, 'status', 'OPEN');
  String get priority => strOr(json, 'priority', 'NORMAL');
  DateTime? get createdAt => DateTime.tryParse(strOr(json, 'createdAt'));
  String? get department => strOf(mapOf(json, 'department') ?? const <String, dynamic>{}, 'name');
  String? get assignee => strOf(mapOf(json, 'assignee') ?? const <String, dynamic>{}, 'name');
}

class TicketComment {
  TicketComment(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get body => strOr(json, 'body');
  String get author => strOr(mapOf(json, 'author') ?? const <String, dynamic>{}, 'name');
  bool get edited => strOf(json, 'editedAt') != null;
  DateTime? get createdAt => DateTime.tryParse(strOr(json, 'createdAt'));
}

class TicketDetail extends TicketRow {
  TicketDetail(super.json);

  String? get description => strOf(json, 'description');
  String get creator => strOr(mapOf(json, 'creator') ?? const <String, dynamic>{}, 'name');
  List<TicketComment> get comments => listOfMaps(json, 'comments').map(TicketComment.new).toList(growable: false);
  DateTime? get resolvedAt => DateTime.tryParse(strOr(json, 'resolvedAt'));
  String? get externalRef => strOf(json, 'externalRef');

  TicketDetail withComment(Map<String, dynamic> comment) => TicketDetail(<String, dynamic>{...json, 'comments': <Object?>[...comments.map((c) => c.json), comment]});
  TicketDetail withStatus(String status) => TicketDetail(<String, dynamic>{...json, 'status': status});
}
