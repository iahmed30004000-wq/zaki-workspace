import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../chat/chat_state.dart' show reportIfSignedOut;
import '../chat/json.dart';
import '../net/api_result.dart';
import '../projects/projects_state.dart' show Loaded;
import '../providers.dart';
import 'guide_models.dart';

/// The articles this person may read (the site decides by their level). Nothing personal in them, so they are simply read again when the screen opens.
class GuideController extends Notifier<Loaded<List<GuideEntry>>> {
  @override
  Loaded<List<GuideEntry>> build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    return const Loaded<List<GuideEntry>>();
  }

  Future<void> refresh() async {
    final r = await ref.read(workspaceApiProvider).getJson('/api/guide');
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: listOfMaps(value, 'articles').map(GuideEntry.new).toList(growable: false), loaded: true, clearFailure: true, closed: false);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 403);
    }
  }
}

final guideProvider = NotifierProvider<GuideController, Loaded<List<GuideEntry>>>(GuideController.new);

class GuideArticleController extends Notifier<Loaded<GuideArticle>> {
  GuideArticleController(this.slug);
  final String slug;

  @override
  Loaded<GuideArticle> build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    return const Loaded<GuideArticle>();
  }

  Future<void> refresh() async {
    final r = await ref.read(workspaceApiProvider).getJson('/api/guide/$slug');
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: GuideArticle(value), loaded: true, clearFailure: true, closed: false);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        // an article the person's level does not offer is «not found», as on the site
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 404 || failure.status == 403);
    }
  }
}

final guideArticleProvider = NotifierProvider.family<GuideArticleController, Loaded<GuideArticle>, String>(GuideArticleController.new);
