import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../chat/chat_state.dart' show reportIfSignedOut;
import '../chat/json.dart';
import '../net/api_result.dart';
import '../projects/projects_state.dart' show Loaded;
import '../providers.dart';
import 'people_models.dart';

/// The staff directory. ⚠️ Names, titles and e-mails of colleagues are read live and never kept on the phone.
class PeopleController extends Notifier<Loaded<List<Person>>> {
  @override
  Loaded<List<Person>> build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    return const Loaded<List<Person>>();
  }

  Future<void> refresh() async {
    final r = await ref.read(workspaceApiProvider).getJson('/api/people');
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: listOfMaps(value, 'people').map(Person.new).toList(growable: false), loaded: true, clearFailure: true, closed: false);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 403 || failure.status == 404);
    }
  }
}

final peopleProvider = NotifierProvider<PeopleController, Loaded<List<Person>>>(PeopleController.new);
