import '../chat/json.dart';
import '../net/api_result.dart';
import '../net/workspace_api.dart';
import 'approvals_models.dart';

class ApprovalsRepository {
  const ApprovalsRepository(this.api);
  final WorkspaceApi api;

  ApiResult<void> _void(ApiResult<Map<String, dynamic>> r) => switch (r) { Ok() => const Ok<void>(null), Err(:final failure) => Err<void>(failure) };

  Future<ApiResult<List<ApprovalItem>>> list(String view) async {
    final r = await api.getJson('/api/approvals', query: <String, String>{'view': view});
    return switch (r) { Ok(:final value) => Ok<List<ApprovalItem>>(listOfMaps(value, 'approvals').map(ApprovalItem.new).toList(growable: false)), Err(:final failure) => Err<List<ApprovalItem>>(failure) };
  }

  Future<ApiResult<ApprovalDetail>> detail(String id) async {
    final r = await api.getJson('/api/approvals/$id');
    return switch (r) { Ok(:final value) => Ok<ApprovalDetail>(ApprovalDetail(mapOf(value, 'approval') ?? const <String, dynamic>{})), Err(:final failure) => Err<ApprovalDetail>(failure) };
  }

  /// [decision]: APPROVE · REJECT · CHANGES; a rejection and a request for changes need a written reason (the site refuses without).
  Future<ApiResult<void>> decide(String id, String decision, String? reason) async =>
      _void(await api.sendJson('POST', '/api/approvals/$id/decide', body: <String, Object?>{'decision': decision, if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim()}));

  Future<ApiResult<void>> cancel(String id) async => _void(await api.sendJson('POST', '/api/approvals/$id/cancel'));

  Future<ApiResult<List<Approver>>> approvers(String workspaceId) async {
    final r = await api.getJson('/api/approvals/approvers', query: <String, String>{'workspaceId': workspaceId});
    return switch (r) { Ok(:final value) => Ok<List<Approver>>(listOfMaps(value, 'approvers').map(Approver.new).toList(growable: false)), Err(:final failure) => Err<List<Approver>>(failure) };
  }

  /// A new request without an amount or files (those stay on the site): the answer is its id.
  Future<ApiResult<String>> create({required String workspaceId, required String title, String? details, required List<String> approverIds}) async {
    final r = await api.sendJson('POST', '/api/approvals', body: <String, Object?>{'workspaceId': workspaceId, 'title': title.trim(), if (details != null && details.trim().isNotEmpty) 'details': details.trim(), 'approverIds': approverIds});
    return switch (r) { Ok(:final value) => Ok<String>(strOr(mapOf(value, 'approval') ?? const <String, dynamic>{}, 'id')), Err(:final failure) => Err<String>(failure) };
  }
}
