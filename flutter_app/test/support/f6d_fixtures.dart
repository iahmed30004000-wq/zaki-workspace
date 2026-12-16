import 'package:zaki_workspace/src/net/api_result.dart';

import 'fakes.dart';

Map<String, dynamic> sheetRowJson(String id, String name, {num? price = 12.5, String currency = 'JOD', bool stale = false, String stock = 'in', String category = 'عناية'}) => <String, dynamic>{'id': id, 'name': name, 'category': category, 'tagline': 'سطر عن $name', 'badges': <String>[], 'stockStatus': stock, 'price': price, 'currency': price == null ? null : currency, 'stale': stale, 'missing': false, 'status': 'APPROVED', 'coverFileId': null};

Map<String, dynamic> productSheetJson(String id, String name, {num? price = 12.5, bool stale = false, String? caution, String? missingSince}) => <String, dynamic>{
      'id': id,
      'name': name,
      'category': 'عناية',
      'data': <String, dynamic>{
        'tagline': 'كريم مرطب',
        'badges': <String>[],
        'sections': <Object>[
          <String, dynamic>{'key': 'benefit', 'title': 'الفائدة', 'kind': 'text', 'text': 'يرطب البشرة'},
          <String, dynamic>{'key': 'how', 'title': 'طريقة الاستخدام', 'kind': 'steps', 'items': <String>['افركي', 'اتركيه']},
          <String, dynamic>{'key': 'empty', 'title': 'فاضي', 'kind': 'text', 'text': ''},
        ],
        'faq': <Object>[<String, dynamic>{'q': 'هل يناسب الحساسة؟', 'a': 'نعم'}],
        if (caution != null) 'caution': <String, dynamic>{'text': caution},
      },
      'external': price == null ? null : <String, dynamic>{'price': price, 'currency': 'JOD', 'offers': <Object>[], 'stockStatus': 'in', 'fetchedAt': '2026-12-13T08:00:00.000Z', 'stale': stale, 'missingSince': ?missingSince},
      'status': 'APPROVED',
      'version': 1,
    };

Map<String, dynamic> campaignRowJson(String id, String title, {String status = 'RUNNING', int items = 3}) => <String, dynamic>{'id': id, 'number': 1, 'title': title, 'status': status, 'startDate': '2026-12-01T00:00:00.000Z', 'endDate': '2026-12-31T00:00:00.000Z', 'department': <String, dynamic>{'id': 'd1', 'name': 'التسويق', 'emoji': null}, '_count': <String, dynamic>{'items': items}};

class FakeKnowledgeServer {
  FakeKnowledgeServer(this.api) {
    final next = api.server;
    api.server = (method, path, query, body) async {
      final r = await _handle(method, path, query, body);
      if (r != null) return r;
      if (next == null) return Err<Map<String, dynamic>>(offlineFailure('appshell.net.offline'));
      return next(method, path, query, body);
    };
  }

  final FakeApi api;
  List<Map<String, dynamic>> rows = <Map<String, dynamic>>[];
  final Map<String, Map<String, dynamic>> sheets = <String, Map<String, dynamic>>{};
  List<Map<String, dynamic>> campaigns = <Map<String, dynamic>>[];
  final Map<String, Map<String, dynamic>> campaignDetails = <String, Map<String, dynamic>>{};
  /// `GET /api/knowledge/<id>/media` per sheet: `{gallery: [...], feedback: [...]}`; a sheet with none answers an empty one.
  final Map<String, Map<String, dynamic>> media = <String, Map<String, dynamic>>{};
  final Map<String, ApiFailure> refuse = <String, ApiFailure>{};
  final List<({String method, String path, Map<String, String> query})> calls = <({String method, String path, Map<String, String> query})>[];

  Future<ApiResult<Map<String, dynamic>>?> _handle(String method, String path, Map<String, String> query, Object? body) async {
    if (!(path.startsWith('/api/knowledge') || path.startsWith('/api/campaigns'))) return null;
    calls.add((method: method, path: path, query: query));
    final refusal = refuse['$method $path'];
    if (refusal != null) return Err<Map<String, dynamic>>(refusal);
    if (path == '/api/knowledge') {
      final q = query['q'];
      return Ok(<String, dynamic>{'configured': true, 'sheets': <Object>[for (final r in rows) if (q == null || (r['name'] as String).contains(q)) r]});
    }
    if (path == '/api/campaigns/mine') return Ok(<String, dynamic>{'campaigns': campaigns});
    final p = path.split('/');
    if (p.length == 5 && p[2] == 'knowledge' && p[4] == 'media') return Ok(media[p[3]] ?? <String, dynamic>{'gallery': <Object>[], 'feedback': <Object>[], 'coverAttachmentId': null, 'canEdit': false});
    if (p.length == 4 && p[2] == 'knowledge') return sheets[p[3]] == null ? Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found","message":"cards.not_found"}')) : Ok(<String, dynamic>{'sheet': sheets[p[3]]});
    if (p.length == 4 && p[2] == 'campaigns') return campaignDetails[p[3]] == null ? Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found","message":"campaign.not_found"}')) : Ok(<String, dynamic>{'campaign': campaignDetails[p[3]]});
    return null;
  }
}
