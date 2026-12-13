import '../chat/json.dart';
import '../net/api_result.dart';
import '../net/workspace_api.dart';
import 'checkins_models.dart';

class CheckinsRepository {
  const CheckinsRepository(this.api);
  final WorkspaceApi api;

  Future<ApiResult<CheckinsToday>> today() async {
    final r = await api.getJson('/api/checkins/today');
    return switch (r) { Ok(:final value) => Ok<CheckinsToday>(CheckinsToday(value)), Err(:final failure) => Err<CheckinsToday>(failure) };
  }

  /// One answer per question, in the order of the questions; the site checks the time, the people and the tasks again.
  Future<ApiResult<void>> answer(List<String> answers, List<String> taskIds) async {
    final r = await api.sendJson('POST', '/api/checkins/answer', body: <String, Object?>{'answers': answers, 'taskIds': taskIds});
    return switch (r) { Ok() => const Ok<void>(null), Err(:final failure) => Err<void>(failure) };
  }

  Future<ApiResult<void>> excuse(bool on) async {
    final r = await api.sendJson('POST', '/api/checkins/excuse', body: <String, Object?>{'on': on});
    return switch (r) { Ok() => const Ok<void>(null), Err(:final failure) => Err<void>(failure) };
  }

  Future<ApiResult<List<HistoryRound>>> history() async {
    final r = await api.getJson('/api/checkins/history');
    return switch (r) { Ok(:final value) => Ok<List<HistoryRound>>(listOfMaps(value, 'rounds').map(HistoryRound.new).toList(growable: false)), Err(:final failure) => Err<List<HistoryRound>>(failure) };
  }
}
