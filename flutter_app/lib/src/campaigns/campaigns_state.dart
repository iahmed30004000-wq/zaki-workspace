import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../chat/chat_state.dart' show reportIfSignedOut;
import '../net/api_result.dart';
import '../projects/projects_state.dart' show Loaded;
import '../providers.dart';
import 'campaigns_models.dart';
import 'campaigns_repository.dart';

final campaignsRepositoryProvider = Provider<CampaignsRepository>((ref) => CampaignsRepository(ref.watch(workspaceApiProvider)));

bool _gone(int? status) => status == 403 || status == 404;

class CampaignsController extends Notifier<Loaded<List<CampaignRow>>> {
  @override
  Loaded<List<CampaignRow>> build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    return const Loaded<List<CampaignRow>>();
  }

  Future<void> refresh() async {
    final r = await ref.read(campaignsRepositoryProvider).mine();
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: value, loaded: true, clearFailure: true, closed: false);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: _gone(failure.status));
    }
  }
}

final campaignsProvider = NotifierProvider<CampaignsController, Loaded<List<CampaignRow>>>(CampaignsController.new);

final campaignProvider = NotifierProvider.family<CampaignController, Loaded<CampaignDetail>, String>(CampaignController.new);

class CampaignController extends Notifier<Loaded<CampaignDetail>> {
  CampaignController(this.id);
  final String id;

  @override
  Loaded<CampaignDetail> build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    return const Loaded<CampaignDetail>();
  }

  Future<void> refresh() async {
    final r = await ref.read(campaignsRepositoryProvider).detail(id);
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: value, loaded: true, clearFailure: true, closed: false);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: _gone(failure.status));
    }
  }
}
