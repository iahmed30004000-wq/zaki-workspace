import '../chat/json.dart';
import '../net/api_result.dart';
import '../net/workspace_api.dart';
import 'campaigns_models.dart';

class CampaignsRepository {
  const CampaignsRepository(this.api);
  final WorkspaceApi api;

  Future<ApiResult<List<CampaignRow>>> mine() async {
    final r = await api.getJson('/api/campaigns/mine');
    return switch (r) { Ok(:final value) => Ok<List<CampaignRow>>(listOfMaps(value, 'campaigns').map(CampaignRow.new).toList(growable: false)), Err(:final failure) => Err<List<CampaignRow>>(failure) };
  }

  Future<ApiResult<CampaignDetail>> detail(String id) async {
    final r = await api.getJson('/api/campaigns/$id');
    return switch (r) { Ok(:final value) => Ok<CampaignDetail>(CampaignDetail(mapOf(value, 'campaign') ?? const <String, dynamic>{})), Err(:final failure) => Err<CampaignDetail>(failure) };
  }
}
