import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../chat/chat_state.dart' show reportIfSignedOut;
import '../net/api_result.dart';
import '../projects/projects_state.dart' show Loaded;
import '../providers.dart';
import 'knowledge_models.dart';
import 'knowledge_repository.dart';

final knowledgeRepositoryProvider = Provider<KnowledgeRepository>((ref) => KnowledgeRepository(ref.watch(workspaceApiProvider)));

bool _gone(int? status) => status == 403 || status == 404;

/// The product sheets. ⚠️ A sheet carries the price the orders system sent and a note for the team, so nothing of it is kept on the phone: it is read live and gone with the session.
class SheetsController extends Notifier<Loaded<SheetList>> {
  @override
  Loaded<SheetList> build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    return const Loaded<SheetList>();
  }

  Future<void> refresh({String? q}) async {
    final r = await ref.read(knowledgeRepositoryProvider).list(q: q);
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

final sheetsProvider = NotifierProvider<SheetsController, Loaded<SheetList>>(SheetsController.new);

/// The pictures of a sheet; null when the site would not give them (the sheet still reads without them).
final sheetMediaProvider = FutureProvider.family<SheetMedia?, String>((ref, id) async {
  ref.watch(sessionProvider.select((s) => s.me?.id));
  final r = await ref.read(knowledgeRepositoryProvider).media(id);
  return r is Ok<SheetMedia> ? r.value : null;
});

final sheetProvider = NotifierProvider.family<SheetController, Loaded<Sheet>, String>(SheetController.new);

class SheetController extends Notifier<Loaded<Sheet>> {
  SheetController(this.id);
  final String id;

  @override
  Loaded<Sheet> build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    return const Loaded<Sheet>();
  }

  Future<void> refresh() async {
    final r = await ref.read(knowledgeRepositoryProvider).sheet(id);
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
