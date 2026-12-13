import '../net/api_result.dart';
import '../net/workspace_api.dart';
import 'notifications_models.dart';

class NotificationsRepository {
  const NotificationsRepository(this.api);
  final WorkspaceApi api;

  Future<ApiResult<NotificationsAnswer>> list() async {
    final r = await api.getJson('/api/notifications');
    return switch (r) { Ok(:final value) => Ok<NotificationsAnswer>(NotificationsAnswer(value)), Err(:final failure) => Err<NotificationsAnswer>(failure) };
  }

  /// Marks these read, or all of the bell's when [ids] is null.
  Future<ApiResult<void>> markRead({List<String>? ids}) async {
    final r = await api.sendJson('POST', '/api/notifications/read', body: ids == null ? const <String, Object?>{'all': true} : <String, Object?>{'ids': ids});
    return switch (r) { Ok() => const Ok<void>(null), Err(:final failure) => Err<void>(failure) };
  }

  Future<ApiResult<void>> delete(String id) async {
    final r = await api.sendJson('DELETE', '/api/notifications/$id');
    return switch (r) { Ok() => const Ok<void>(null), Err(:final failure) => Err<void>(failure) };
  }
}
