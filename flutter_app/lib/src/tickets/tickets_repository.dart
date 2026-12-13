import '../chat/json.dart';
import '../net/api_result.dart';
import '../net/workspace_api.dart';
import 'tickets_models.dart';

class TicketsRepository {
  const TicketsRepository(this.api);
  final WorkspaceApi api;

  Future<ApiResult<List<TicketRow>>> mine() async {
    final r = await api.getJson('/api/tickets/mine');
    return switch (r) { Ok(:final value) => Ok<List<TicketRow>>(listOfMaps(value, 'tickets').map(TicketRow.new).toList(growable: false)), Err(:final failure) => Err<List<TicketRow>>(failure) };
  }

  Future<ApiResult<TicketDetail>> detail(String id) async {
    final r = await api.getJson('/api/tickets/$id/detail');
    return switch (r) { Ok(:final value) => Ok<TicketDetail>(TicketDetail(mapOf(value, 'ticket') ?? const <String, dynamic>{})), Err(:final failure) => Err<TicketDetail>(failure) };
  }

  Future<ApiResult<void>> setStatus(String id, String status) async {
    final r = await api.sendJson('PATCH', '/api/tickets/$id', body: <String, Object?>{'status': status});
    return switch (r) { Ok() => const Ok<void>(null), Err(:final failure) => Err<void>(failure) };
  }

  /// The answer is the new comment (as the site wrote it).
  Future<ApiResult<Map<String, dynamic>>> comment(String id, String body) async {
    final r = await api.sendJson('POST', '/api/tickets/$id/detail', body: <String, Object?>{'body': body.trim()});
    return switch (r) { Ok(:final value) => Ok<Map<String, dynamic>>(mapOf(value, 'comment') ?? const <String, dynamic>{}), Err(:final failure) => Err<Map<String, dynamic>>(failure) };
  }
}
