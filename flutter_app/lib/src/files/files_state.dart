import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../chat/chat_state.dart' show reportIfSignedOut;
import '../chat/local_file.dart';
import '../net/api_result.dart';
import '../projects/projects_state.dart' show Loaded, WriteOutcome;
import '../providers.dart';
import 'files_models.dart';
import 'files_repository.dart';

final filesRepositoryProvider = Provider<FilesRepository>((ref) => FilesRepository(ref.watch(workspaceApiProvider)));

const String filesCacheKey = 'files';

class LibraryState {
  const LibraryState({this.list = const Loaded<FilesAnswer>(), this.uploads = const <UploadItem>[]});
  final Loaded<FilesAnswer> list;
  final List<UploadItem> uploads;

  LibraryState copyWith({Loaded<FilesAnswer>? list, List<UploadItem>? uploads}) => LibraryState(list: list ?? this.list, uploads: uploads ?? this.uploads);
}

/// The library: the kept copy first, then the site's answer; uploads one after the other with their own progress lines (a refused or lost one stays on screen with its reason).
class LibraryController extends Notifier<LibraryState> {
  @override
  LibraryState build() {
    final who = ref.watch(sessionProvider.select((s) => s.me?.id));
    if (who != null) unawaited(Future<void>.microtask(_start));
    return const LibraryState();
  }

  FilesRepository get _repo => ref.read(filesRepositoryProvider);

  Future<void> _start() async {
    final cached = await ref.read(kvStoreProvider).read(filesCacheKey);
    if (!ref.mounted) return;
    if (cached is Map<String, dynamic> && state.list.data == null) state = state.copyWith(list: state.list.copyWith(data: FilesAnswer(cached), loaded: true));
    await refresh();
  }

  Future<void> refresh() async {
    final r = await _repo.list();
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(list: state.list.copyWith(data: value, loaded: true, clearFailure: true, closed: false));
        unawaited(ref.read(kvStoreProvider).write(filesCacheKey, value.json));
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(list: state.list.copyWith(loaded: true, failure: failure, closed: failure.status == 403));
    }
  }

  /// Sends the picked files one after the other. A file the phone itself can see is empty is not sent; a refusal stays on the line with the site's words.
  Future<void> upload(List<LocalFile> files) async {
    for (final f in files) {
      if (!ref.mounted) return;
      final item = UploadItem(name: f.name);
      state = state.copyWith(uploads: <UploadItem>[...state.uploads, item]);
      void set(UploadItem Function(UploadItem) change) {
        if (!ref.mounted) return;
        state = state.copyWith(uploads: <UploadItem>[for (final u in state.uploads) u.name == item.name && u.failure == null ? change(u) : u]);
      }

      final r = await _repo.upload(filePath: f.path, fileName: f.name, onProgress: (p) => set((u) => u.copyWith(progress: p)));
      if (!ref.mounted) return;
      switch (r) {
        case Ok():
          state = state.copyWith(uploads: <UploadItem>[for (final u in state.uploads) if (u.name != f.name || u.failure != null) u]);
        case Err(:final failure):
          reportIfSignedOut(ref, failure);
          set((u) => u.copyWith(failure: failure.message));
      }
    }
    await refresh();
  }

  void dismissUpload(String name) => state = state.copyWith(uploads: <UploadItem>[for (final u in state.uploads) if (u.name != name || u.failure == null) u]);

  Future<WriteOutcome> delete(String id) async {
    final r = await _repo.delete(id);
    if (!ref.mounted) return const WriteOutcome();
    switch (r) {
      case Ok():
        unawaited(refresh());
        return const WriteOutcome();
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        return WriteOutcome(failure);
    }
  }
}

final libraryProvider = NotifierProvider<LibraryController, LibraryState>(LibraryController.new);
