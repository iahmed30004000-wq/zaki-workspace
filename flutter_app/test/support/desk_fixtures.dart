import 'package:zaki_workspace/src/net/api_result.dart';

import 'fakes.dart';

Map<String, dynamic> approvalJson(String id, String title, {String status = 'PENDING', String requester = 'سارة', String? waitingOn = 'أحمد', Map<String, dynamic>? amount, bool amountHidden = false}) => <String, dynamic>{
      'id': id,
      'workspaceId': 's1',
      'workspaceName': 'المبيعات',
      'title': title,
      'status': status,
      'version': 1,
      'currentStep': 0,
      'requester': <String, dynamic>{'id': 'u2', 'name': requester},
      'amount': amount,
      if (amountHidden) 'amountHidden': true,
      'createdAt': '2026-12-10T10:00:00.000Z',
      'updatedAt': '2026-12-10T10:00:00.000Z',
      'decidedAt': null,
      'steps': <Object>[],
      'waitingOn': waitingOn == null ? null : <String, dynamic>{'id': 'u1', 'name': waitingOn},
      'fromForm': false,
    };

Map<String, dynamic> approvalDetailJson(String id, String title, {String status = 'PENDING', bool canDecide = true, bool canCancel = false, bool oversight = false, Map<String, dynamic>? amount, List<Map<String, dynamic>> files = const <Map<String, dynamic>>[]}) => <String, dynamic>{
      ...approvalJson(id, title, status: status, amount: amount),
      'details': 'نحتاج موافقتك على الشراء',
      'linkedTo': null,
      'attachments': files,
      'stepsDetail': <Object>[
        <String, dynamic>{'id': 'st1', 'version': 1, 'position': 0, 'approver': <String, dynamic>{'id': 'u1', 'name': 'أحمد'}, 'status': 'PENDING', 'reason': null, 'decidedAt': null},
        <String, dynamic>{'id': 'st2', 'version': 1, 'position': 1, 'approver': <String, dynamic>{'id': 'u3', 'name': 'ليلى'}, 'status': 'PENDING', 'reason': null, 'decidedAt': null},
      ],
      'previous': <Object>[],
      'form': null,
      'formFill': null,
      'you': <String, dynamic>{'requester': false, 'approver': true, 'canDecide': canDecide, 'canCancel': canCancel, 'canResubmit': false, 'oversight': oversight},
    };

Map<String, dynamic> ticketRowJson(String id, int number, String title, {String status = 'OPEN', String priority = 'NORMAL'}) => <String, dynamic>{
      'id': id,
      'number': number,
      'title': title,
      'status': status,
      'priority': priority,
      'createdAt': '2026-12-10T10:00:00.000Z',
      'department': <String, dynamic>{'id': 'd1', 'name': 'الدعم', 'emoji': null},
      'assignee': <String, dynamic>{'id': 'u1', 'name': 'أحمد'},
    };

Map<String, dynamic> ticketDetailJson(String id, int number, String title, {String status = 'OPEN', List<Map<String, dynamic>> comments = const <Map<String, dynamic>>[]}) => <String, dynamic>{
      ...ticketRowJson(id, number, title, status: status),
      'description': 'العميل ما وصله الطلب',
      'creator': <String, dynamic>{'id': 'u2', 'name': 'سارة'},
      'comments': comments,
      'activities': <Object>[],
    };

Map<String, dynamic> ideaJson(String id, String title, {String status = 'NEW', int votes = 2, bool voted = false, bool shared = false, String? taskId}) => <String, dynamic>{
      'id': id,
      'title': title,
      'description': null,
      'status': status,
      'taskId': taskId,
      'creatorName': 'سارة',
      'voteCount': votes,
      'votedByMe': voted,
      'shared': shared,
      'spaceName': 'المبيعات',
      'createdAt': '2026-12-10T10:00:00.000Z',
    };

/// The approvals, the tickets and the ideas as the site answers them. Built last, so it answers its own paths first.
class FakeDeskServer {
  FakeDeskServer(this.api) {
    final next = api.server;
    api.server = (method, path, query, body) async {
      final r = await _handle(method, path, query, body);
      if (r != null) return r;
      if (next == null) return Err<Map<String, dynamic>>(offlineFailure('appshell.net.offline'));
      return next(method, path, query, body);
    };
  }

  final FakeApi api;
  final Map<String, List<Map<String, dynamic>>> approvals = <String, List<Map<String, dynamic>>>{};
  final Map<String, Map<String, dynamic>> approvalDetails = <String, Map<String, dynamic>>{};
  final Map<String, ApiFailure> viewFailures = <String, ApiFailure>{};
  List<Map<String, dynamic>> approvers = <Map<String, dynamic>>[<String, dynamic>{'id': 'u3', 'name': 'ليلى'}, <String, dynamic>{'id': 'u4', 'name': 'خالد'}];
  List<Map<String, dynamic>> tickets = <Map<String, dynamic>>[];
  final Map<String, Map<String, dynamic>> ticketDetails = <String, Map<String, dynamic>>{};
  List<Map<String, dynamic>> ideas = <Map<String, dynamic>>[];
  final Map<String, ApiFailure> refuse = <String, ApiFailure>{};
  final List<({String method, String path, Object? body})> writes = <({String method, String path, Object? body})>[];

  List<({String method, String path, Object? body})> wrote(String method, String part) => writes.where((w) => w.method == method && w.path.contains(part)).toList(growable: false);

  Future<ApiResult<Map<String, dynamic>>?> _handle(String method, String path, Map<String, String> query, Object? body) async {
    if (!(path.startsWith('/api/approvals') || path.startsWith('/api/tickets') || path.startsWith('/api/ideas'))) return null;
    if (method != 'GET') {
      writes.add((method: method, path: path, body: body));
      final refusal = refuse['$method $path'];
      if (refusal != null) return Err<Map<String, dynamic>>(refusal);
    }
    final p = path.split('/');
    if (method == 'GET' && path == '/api/approvals') {
      final view = query['view'] ?? 'mine';
      if (viewFailures[view] != null) return Err<Map<String, dynamic>>(viewFailures[view]!);
      return Ok(<String, dynamic>{'approvals': approvals[view] ?? <Map<String, dynamic>>[]});
    }
    if (method == 'GET' && path == '/api/approvals/approvers') return Ok(<String, dynamic>{'approvers': approvers});
    if (method == 'POST' && path == '/api/approvals') return Ok(<String, dynamic>{'approval': <String, dynamic>{'id': 'anew'}});
    if (p.length >= 4 && p[2] == 'approvals') {
      final id = p[3];
      if (method == 'GET' && p.length == 4) return approvalDetails[id] == null ? Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found","message":"approvals.not_found"}')) : Ok(<String, dynamic>{'approval': approvalDetails[id]});
      if (method == 'POST' && p.length == 5 && p[4] == 'decide') {
        final decision = (body! as Map)['decision'];
        approvalDetails[id] = <String, dynamic>{...approvalDetails[id]!, 'status': decision == 'APPROVE' ? 'APPROVED' : decision == 'REJECT' ? 'REJECTED' : 'CHANGES_REQUESTED', 'you': <String, dynamic>{...(approvalDetails[id]!['you'] as Map<String, dynamic>), 'canDecide': false}};
        return Ok(<String, dynamic>{'approval': approvalDetails[id]});
      }
      if (method == 'POST' && p.length == 5 && p[4] == 'cancel') {
        approvalDetails[id] = <String, dynamic>{...approvalDetails[id]!, 'status': 'CANCELLED', 'you': <String, dynamic>{...(approvalDetails[id]!['you'] as Map<String, dynamic>), 'canCancel': false}};
        return Ok(<String, dynamic>{'approval': approvalDetails[id]});
      }
    }
    if (method == 'GET' && path == '/api/tickets/mine') return Ok(<String, dynamic>{'tickets': tickets});
    if (p.length >= 4 && p[2] == 'tickets') {
      final id = p[3];
      if (method == 'GET' && p.length == 5 && p[4] == 'detail') return ticketDetails[id] == null ? Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found","message":"ticket.not_found"}')) : Ok(<String, dynamic>{'ticket': ticketDetails[id]});
      if (method == 'PATCH' && p.length == 4) {
        ticketDetails[id] = <String, dynamic>{...ticketDetails[id]!, 'status': (body! as Map)['status']};
        return Ok(<String, dynamic>{'ticket': ticketDetails[id]});
      }
      if (method == 'POST' && p.length == 5 && p[4] == 'detail') {
        final c = <String, dynamic>{'id': 'cm-${DateTime.now().microsecondsSinceEpoch}', 'body': (body! as Map)['body'], 'createdAt': '2026-12-12T09:00:00.000Z', 'author': <String, dynamic>{'id': 'u1', 'name': 'أحمد'}};
        return Ok(<String, dynamic>{'comment': c});
      }
    }
    if (method == 'GET' && path == '/api/ideas') return Ok(<String, dynamic>{'ideas': ideas});
    if (method == 'POST' && path == '/api/ideas') {
      ideas = <Map<String, dynamic>>[ideaJson('inew', (body! as Map)['title'] as String, votes: 0), ...ideas];
      return Ok(<String, dynamic>{'idea': ideas.first});
    }
    if (p.length >= 4 && p[2] == 'ideas') {
      final id = p[3];
      if (method == 'POST' && p.length == 5 && p[4] == 'vote') {
        final i = ideas.firstWhere((x) => x['id'] == id);
        return Ok(<String, dynamic>{'voted': i['votedByMe'] != true});
      }
      if (method == 'DELETE' && p.length == 4) {
        ideas = <Map<String, dynamic>>[for (final i in ideas) if (i['id'] != id) i];
        return const Ok(<String, dynamic>{'ok': true});
      }
      return Ok(<String, dynamic>{'idea': ideas.firstWhere((x) => x['id'] == id)});
    }
    return null;
  }
}
