import 'package:zaki_workspace/src/net/api_result.dart';

import 'fakes.dart';

Map<String, dynamic> calTask(String id, String key, String title, String due) => <String, dynamic>{'id': id, 'key': key, 'title': title, 'dueDate': due};

Map<String, dynamic> todayJson({bool enabled = true, bool round = true, bool participant = true, bool answered = false, bool excused = false, bool canEdit = true, List<Map<String, dynamic>>? team, List<String> myAnswers = const <String>[]}) => <String, dynamic>{
      'enabled': enabled,
      'canManage': false,
      'timeZone': 'Asia/Amman',
      'day': '2026-12-13',
      'schedule': <String, dynamic>{'timeOfDay': '09:00', 'weekdays': <int>[0, 1, 2, 3, 4]},
      'round': round ? <String, dynamic>{'id': 'r1', 'day': '2026-12-13', 'questions': <String>['سؤال أول', 'سؤال ثاني'], 'open': true, 'openedAt': '2026-12-13T06:00:00.000Z', 'closesAt': '2026-12-13T21:59:00.000Z'} : null,
      'me': round ? <String, dynamic>{'participant': participant, 'answered': answered, 'excused': excused, 'answers': myAnswers, 'taskIds': <String>[], 'tasks': <Object>[], 'canEdit': canEdit} : null,
      'myTasks': <Object>[<String, dynamic>{'id': 't1', 'title': 'مهمة الشحن'}],
      'roster': <Object>[
        <String, dynamic>{'userId': 'u1', 'name': 'أحمد', 'status': answered ? 'answered' : 'pending'},
        <String, dynamic>{'userId': 'u2', 'name': 'سارة', 'status': 'answered'},
      ],
      'counts': <String, dynamic>{'answered': answered ? 2 : 1, 'excused': 0, 'pending': answered ? 0 : 1, 'missed': 0},
      'team': team,
    };

Map<String, dynamic> teamAnswer(String name, List<String> answers) => <String, dynamic>{'userId': 'u2', 'userName': name, 'answers': answers, 'tasks': <Object>[], 'submittedAt': '2026-12-13T07:00:00.000Z', 'editedAt': null};

Map<String, dynamic> customerJson(String id, String name, {String? company, String? phone}) => <String, dynamic>{'id': id, 'name': name, 'company': company, 'email': null, 'phone': phone, 'notes': null, 'createdAt': '2026-12-01T10:00:00.000Z'};

Map<String, dynamic> oppJson(String id, String title, {String stage = 'LEAD', Object? value, String customerId = 'c1', String customerName = 'شركة النور'}) => <String, dynamic>{'id': id, 'customerId': customerId, 'title': title, 'stage': stage, 'value': value, 'notes': null, 'customer': <String, dynamic>{'id': customerId, 'name': customerName, 'company': null}};

/// The calendar, the daily check-ins and the customers as the site answers them. Built last, so it answers its own paths first.
class FakeF6bServer {
  FakeF6bServer(this.api) {
    final next = api.server;
    api.server = (method, path, query, body) async {
      final r = await _handle(method, path, query, body);
      if (r != null) return r;
      if (next == null) return Err<Map<String, dynamic>>(offlineFailure('appshell.net.offline'));
      return next(method, path, query, body);
    };
  }

  final FakeApi api;
  final List<Map<String, dynamic>> calendarTasks = <Map<String, dynamic>>[];
  final Map<String, List<Map<String, dynamic>>> calendarByMonth = <String, List<Map<String, dynamic>>>{};
  Map<String, dynamic> today = todayJson();
  List<Map<String, dynamic>> history = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> customers = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> opportunities = <Map<String, dynamic>>[];
  final Map<String, ApiFailure> refuse = <String, ApiFailure>{};
  final List<({String method, String path, Object? body, Map<String, String> query})> calls = <({String method, String path, Object? body, Map<String, String> query})>[];

  List<({String method, String path, Object? body, Map<String, String> query})> wrote(String method, String part) => calls.where((w) => w.method == method && w.path.contains(part)).toList(growable: false);

  Future<ApiResult<Map<String, dynamic>>?> _handle(String method, String path, Map<String, String> query, Object? body) async {
    if (!(path.startsWith('/api/calendar') || path.startsWith('/api/checkins') || path.startsWith('/api/crm'))) return null;
    calls.add((method: method, path: path, body: body, query: query));
    final refusal = refuse['$method $path'];
    if (refusal != null) return Err<Map<String, dynamic>>(refusal);
    final p = path.split('/');
    if (path == '/api/calendar') {
      final month = query['month'] ?? '2026-12';
      final list = calendarByMonth[month] ?? (month == '2026-12' ? calendarTasks : <Map<String, dynamic>>[]);
      return Ok(<String, dynamic>{'month': month, 'todayIso': '2026-12-13', 'timeZone': 'Asia/Amman', 'space': <String, dynamic>{'id': 's1', 'name': 'المبيعات'}, 'mine': query['mine'] == '1', 'tasks': list});
    }
    if (path == '/api/checkins/today') return Ok(today);
    if (path == '/api/checkins/history') return Ok(<String, dynamic>{'timeZone': 'Asia/Amman', 'from': '2026-11-13', 'to': '2026-12-13', 'people': <Object>[], 'rounds': history});
    if (path == '/api/checkins/answer' && method == 'POST') {
      final answers = ((body! as Map)['answers'] as List).cast<String>();
      today = todayJson(answered: true, myAnswers: answers, team: <Map<String, dynamic>>[teamAnswer('سارة', <String>['خلّصت التقرير', 'بدي أرسل العرض'])]);
      return Ok(<String, dynamic>{'ok': true});
    }
    if (path == '/api/checkins/excuse' && method == 'POST') {
      today = todayJson(excused: (body! as Map)['on'] != false);
      return Ok(<String, dynamic>{'ok': true});
    }
    if (path == '/api/crm/customers') {
      if (method == 'POST') {
        final b = body! as Map;
        final made = customerJson('cnew', b['name'] as String, company: b['company'] as String?, phone: b['phone'] as String?);
        customers = <Map<String, dynamic>>[made, ...customers];
        return Ok(<String, dynamic>{'customer': made});
      }
      return Ok(<String, dynamic>{'customers': customers});
    }
    if (p.length == 5 && p[3] == 'customers') {
      final id = p[4];
      final found = customers.where((c) => c['id'] == id);
      if (found.isEmpty) return Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found","message":"crm.not_found"}'));
      if (method == 'DELETE') {
        customers = <Map<String, dynamic>>[for (final c in customers) if (c['id'] != id) c];
        return Ok(<String, dynamic>{'ok': true});
      }
      if (method == 'PATCH') {
        final b = body! as Map;
        customers = <Map<String, dynamic>>[for (final c in customers) c['id'] == id ? <String, dynamic>{...c, ...b.cast<String, dynamic>()} : c];
        return Ok(<String, dynamic>{'customer': customers.firstWhere((c) => c['id'] == id)});
      }
      return Ok(<String, dynamic>{'customer': <String, dynamic>{...found.first, 'opportunities': <Object>[for (final o in opportunities) if (o['customerId'] == id) o]}});
    }
    if (path == '/api/crm/opportunities') {
      if (method == 'POST') {
        final b = body! as Map;
        final made = oppJson('onew', b['title'] as String, stage: b['stage'] as String, value: b['value'], customerId: b['customerId'] as String);
        opportunities = <Map<String, dynamic>>[made, ...opportunities];
        return Ok(<String, dynamic>{'opportunity': made});
      }
      return Ok(<String, dynamic>{'opportunities': opportunities});
    }
    if (p.length == 5 && p[3] == 'opportunities' && method == 'PATCH') {
      final b = body! as Map;
      opportunities = <Map<String, dynamic>>[for (final o in opportunities) o['id'] == p[4] ? <String, dynamic>{...o, ...b.cast<String, dynamic>()} : o];
      return Ok(<String, dynamic>{'opportunity': opportunities.firstWhere((o) => o['id'] == p[4])});
    }
    return null;
  }
}
