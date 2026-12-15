import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../chat/json.dart';
import '../net/api_result.dart';
import '../providers.dart';

/// The owner's company numbers of «اليوم» (`GET /api/control-panel/home`, `kpis`). The site answers «not found» to anybody who is not the owner, so for
/// them there is nothing to show and nothing is drawn. Counts only; a rate that has nothing to divide by is `null` (shown «—», never 0).
class CompanyNumbers {
  const CompanyNumbers({required this.overdue, required this.doneToday, required this.onTimeRate, required this.active, required this.staff});

  factory CompanyNumbers.fromJson(Map<String, dynamic> json) {
    final k = mapOf(json, 'kpis') ?? const <String, dynamic>{};
    final rate = k['onTimeRate'];
    return CompanyNumbers(
      overdue: intOr(k, 'overdue'),
      doneToday: intOr(k, 'doneToday'),
      onTimeRate: rate is num ? rate.round() : null,
      active: intOr(k, 'activeToday'),
      staff: intOr(k, 'staff'),
    );
  }

  final int overdue;
  final int doneToday;
  final int? onTimeRate;
  final int active;
  final int staff;
}

/// «واحد متصل»: how many of the people are at their screen right now (`GET /api/presence`). The site hides the dock (404/403) or sends nobody, then there
/// is no line.
class Presence {
  const Presence({required this.online});

  factory Presence.fromJson(Map<String, dynamic> json) => Presence(online: intOr(json, 'onlineCount'));

  final int online;
}

/// `null`: not the owner, or the door is closed: the card is not drawn. Re-read when «اليوم» is pulled down (`ref.invalidate`).
final companyNumbersProvider = FutureProvider.autoDispose<CompanyNumbers?>((ref) async {
  final r = await ref.watch(workspaceApiProvider).getJson('/api/control-panel/home');
  return switch (r) { Ok(:final value) => CompanyNumbers.fromJson(value), Err() => null };
});

final presenceProvider = FutureProvider.autoDispose<Presence?>((ref) async {
  final r = await ref.watch(workspaceApiProvider).getJson('/api/presence');
  return switch (r) { Ok(:final value) => Presence.fromJson(value), Err() => null };
});
