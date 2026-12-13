import '../net/api_result.dart';
import '../net/workspace_api.dart';
import 'time_models.dart';

class TimeRepository {
  const TimeRepository(this.api);
  final WorkspaceApi api;

  Future<ApiResult<MyTime>> mine() async {
    final r = await api.getJson('/api/time/me');
    return switch (r) { Ok(:final value) => Ok<MyTime>(MyTime(value, DateTime.now())), Err(:final failure) => Err<MyTime>(failure) };
  }

  /// [from]/[to] are the company's days (`YYYY-MM-DD`); none: the site's own default, this week.
  Future<ApiResult<TimeReportAnswer>> report({String? from, String? to}) async {
    final r = await api.getJson('/api/time/report', query: <String, String>{'from': ?from, 'to': ?to});
    return switch (r) { Ok(:final value) => Ok<TimeReportAnswer>(TimeReportAnswer(value)), Err(:final failure) => Err<TimeReportAnswer>(failure) };
  }

  Future<ApiResult<TaskTime>> ofTask(String taskId) async {
    final r = await api.getJson('/api/tasks/$taskId/time');
    return switch (r) { Ok(:final value) => Ok<TaskTime>(TaskTime(value, DateTime.now())), Err(:final failure) => Err<TaskTime>(failure) };
  }

  Future<ApiResult<StartAnswer>> start(String taskId) async {
    final r = await api.sendJson('POST', '/api/tasks/$taskId/time/start');
    return switch (r) { Ok(:final value) => Ok<StartAnswer>(StartAnswer(value)), Err(:final failure) => Err<StartAnswer>(failure) };
  }

  Future<ApiResult<void>> stop() async {
    final r = await api.sendJson('POST', '/api/time/stop');
    return switch (r) { Ok() => const Ok<void>(null), Err(:final failure) => Err<void>(failure) };
  }

  Future<ApiResult<void>> delete(String entryId) async {
    final r = await api.sendJson('DELETE', '/api/time/$entryId');
    return switch (r) { Ok() => const Ok<void>(null), Err(:final failure) => Err<void>(failure) };
  }
}
