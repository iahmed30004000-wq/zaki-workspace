import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../chat/chat_state.dart' show reportIfSignedOut;
import '../chat/json.dart';
import '../net/api_result.dart';
import '../projects/projects_state.dart' show Loaded;
import '../providers.dart';

class DeptMember {
  DeptMember(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get name => strOr(json, 'name');
  String? get jobTitle => strOf(json, 'jobTitle');
}

/// One department of `GET /api/departments`: its people and the numbers the site counts for the viewer (only the spaces the viewer may open).
class Department {
  Department(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get name => strOr(json, 'name');
  String get emoji => strOr(json, 'emoji');
  String? get leadId => strOf(json, 'leadId');
  List<DeptMember> get members => listOfMaps(json, 'members').map(DeptMember.new).toList(growable: false);
  int get projects => intOr(json, 'projectsCount');
  int get open => intOr(json, 'openTasks');
  int get overdue => intOr(json, 'overdueTasks');
  int get tickets => intOr(json, 'openTickets');
  String? get leadName {
    for (final m in members) {
      if (m.id == leadId) return m.name;
    }
    return null;
  }
}

/// The departments with their people. ⚠️ It is the staff directory, so it is read live and never kept on the phone; a person without the directory switch, or an external partner, is refused by the site.
class DepartmentsController extends Notifier<Loaded<List<Department>>> {
  @override
  Loaded<List<Department>> build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    return const Loaded<List<Department>>();
  }

  Future<void> refresh() async {
    final r = await ref.read(workspaceApiProvider).getJson('/api/departments');
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: listOfMaps(value, 'departments').map(Department.new).toList(growable: false), loaded: true, clearFailure: true, closed: false);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: failure.status == 403 || failure.status == 404);
    }
  }
}

final departmentsProvider = NotifierProvider<DepartmentsController, Loaded<List<Department>>>(DepartmentsController.new);
