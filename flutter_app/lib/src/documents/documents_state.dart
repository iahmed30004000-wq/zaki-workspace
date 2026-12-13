import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../chat/chat_state.dart' show reportIfSignedOut;
import '../net/api_result.dart';
import '../projects/projects_state.dart' show Loaded, WriteOutcome;
import '../providers.dart';
import 'documents_models.dart';
import 'documents_repository.dart';

final documentsRepositoryProvider = Provider<DocumentsRepository>((ref) => DocumentsRepository(ref.watch(workspaceApiProvider)));

class DocsState {
  const DocsState({this.space, this.list, this.loaded = false, this.failure, this.closed = false});
  final SpaceChoice? space;
  final DocList? list;
  final bool loaded;
  final ApiFailure? failure;
  final bool closed;

  /// Loaded, and the site says the person is in no space.
  bool get noSpace => loaded && space == null && failure == null;
}

/// The documents of the space the person is in. ⚠️ A document is the team's own text, so nothing of it is kept on the phone: it is read live and gone with the session.
class DocumentsController extends Notifier<DocsState> {
  @override
  DocsState build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    return const DocsState();
  }

  DocumentsRepository get _repo => ref.read(documentsRepositoryProvider);

  Future<void> refresh() async {
    final s = await _repo.currentSpace();
    if (!ref.mounted) return;
    switch (s) {
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = DocsState(loaded: true, failure: failure, closed: failure.status == 403 || failure.status == 404, space: state.space, list: state.list);
        return;
      case Ok(:final value):
        if (value == null) {
          state = const DocsState(loaded: true);
          return;
        }
        final space = value;
        final l = await _repo.list(space.id);
        if (!ref.mounted) return;
        switch (l) {
          case Ok(:final value):
            state = DocsState(space: space, list: value, loaded: true);
          case Err(:final failure):
            reportIfSignedOut(ref, failure);
            state = DocsState(space: space, list: state.list, loaded: true, failure: failure, closed: failure.status == 403 || failure.status == 404);
        }
    }
  }

  Future<WriteOutcome> create(String title) async {
    final spaceId = state.space?.id;
    if (spaceId == null) return const WriteOutcome();
    final r = await _repo.create(spaceId, title);
    if (!ref.mounted) return const WriteOutcome();
    switch (r) {
      case Ok(:final value):
        unawaited(refresh());
        return WriteOutcome(null, value.id);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        return WriteOutcome(failure);
    }
  }
}

final documentsProvider = NotifierProvider<DocumentsController, DocsState>(DocumentsController.new);

/// One document, read live.
final documentProvider = NotifierProvider.family<DocumentController, Loaded<DocFull>, String>(DocumentController.new);

class DocumentController extends Notifier<Loaded<DocFull>> {
  DocumentController(this.id);
  final String id;

  @override
  Loaded<DocFull> build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    return const Loaded<DocFull>();
  }

  DocumentsRepository get _repo => ref.read(documentsRepositoryProvider);

  Future<DocFull?> refresh() async {
    final r = await _repo.read(id);
    if (!ref.mounted) return null;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: value, loaded: true, clearFailure: true, closed: false);
        return value;
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 403 || failure.status == 404);
        return null;
    }
  }

  /// Saves from [version]. A 409 (`docs.conflict`) means somebody saved before: the answer says so, and the document as it is now is read into the state, so the screen can offer both copies — nothing is overwritten.
  Future<WriteOutcome> save(int version, String title, String content) async {
    final r = await _repo.save(id, version, title, content);
    if (!ref.mounted) return const WriteOutcome();
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: value, clearFailure: true);
        return const WriteOutcome();
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        if (failure.key == 'docs.conflict') await refresh();
        return WriteOutcome(failure);
    }
  }

  Future<WriteOutcome> share(bool shared) async {
    final r = await _repo.share(id, shared);
    if (!ref.mounted) return const WriteOutcome();
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: value);
        return const WriteOutcome();
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        return WriteOutcome(failure);
    }
  }

  Future<WriteOutcome> archive() async {
    final r = await _repo.archive(id);
    if (!ref.mounted) return const WriteOutcome();
    switch (r) {
      case Ok():
        unawaited(ref.read(documentsProvider.notifier).refresh());
        return const WriteOutcome();
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        return WriteOutcome(failure);
    }
  }
}
