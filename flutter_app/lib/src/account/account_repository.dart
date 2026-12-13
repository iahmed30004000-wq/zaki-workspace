import '../chat/json.dart';
import '../net/api_result.dart';
import '../net/workspace_api.dart';
import 'account_models.dart';

class AccountRepository {
  const AccountRepository(this.api);
  final WorkspaceApi api;

  Future<ApiResult<List<DeviceSession>>> sessions() async {
    final r = await api.getJson('/api/me/sessions');
    return switch (r) { Ok(:final value) => Ok<List<DeviceSession>>(listOfMaps(value, 'sessions').map(DeviceSession.new).toList(growable: false)), Err(:final failure) => Err<List<DeviceSession>>(failure) };
  }

  Future<ApiResult<void>> endSession(String id) async {
    final r = await api.sendJson('DELETE', '/api/me/sessions/$id');
    return switch (r) { Ok() => const Ok<void>(null), Err(:final failure) => Err<void>(failure) };
  }

  /// Ends every session of the person, this one included (the site bumps the session version).
  Future<ApiResult<void>> logoutEverywhere() async {
    final r = await api.sendJson('POST', '/api/me/logout-everywhere');
    return switch (r) { Ok() => const Ok<void>(null), Err(:final failure) => Err<void>(failure) };
  }

  /// «إخفاء آخر ظهوري»: null when the company switched the feature off or the person is an external partner (the site answers 404 / 403).
  Future<ApiResult<bool>> hideLastSeen() async {
    final r = await api.getJson('/api/me/last-seen');
    return switch (r) { Ok(:final value) => Ok<bool>(boolOf(value, 'hide')), Err(:final failure) => Err<bool>(failure) };
  }

  Future<ApiResult<bool>> setHideLastSeen(bool hide) async {
    final r = await api.sendJson('PATCH', '/api/me/last-seen', body: <String, Object?>{'hide': hide});
    return switch (r) { Ok(:final value) => Ok<bool>(boolOf(value, 'hide', hide)), Err(:final failure) => Err<bool>(failure) };
  }

  /// «المظهر»: saves the person's theme on the site (it follows them to every device).
  Future<ApiResult<void>> setTheme(String key) async {
    final r = await api.sendJson('POST', '/api/me/theme', body: <String, Object?>{'theme': key});
    return switch (r) { Ok() => const Ok<void>(null), Err(:final failure) => Err<void>(failure) };
  }
}
