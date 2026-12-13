import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../chat/chat_state.dart' show reportIfSignedOut;
import '../net/api_result.dart';
import '../projects/projects_state.dart' show Loaded, WriteOutcome;
import '../providers.dart';
import 'crm_models.dart';
import 'crm_repository.dart';

final crmRepositoryProvider = Provider<CrmRepository>((ref) => CrmRepository(ref.watch(workspaceApiProvider)));

bool _gone(int? status) => status == 403 || status == 404;

/// The customers. ⚠️ Customer data is private, so it is read live and never put in the phone's local copy; it is gone with the session.
class CustomersController extends Notifier<Loaded<List<Customer>>> {
  @override
  Loaded<List<Customer>> build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    return const Loaded<List<Customer>>();
  }

  CrmRepository get _repo => ref.read(crmRepositoryProvider);

  Future<void> refresh() async {
    final r = await _repo.customers();
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: value, loaded: true, clearFailure: true, closed: false);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: _gone(failure.status));
    }
  }

  Future<WriteOutcome> create(String name, String? company, String? email, String? phone, String? notes) async {
    final r = await _repo.createCustomer(name, company, email, phone, notes);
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

final customersProvider = NotifierProvider<CustomersController, Loaded<List<Customer>>>(CustomersController.new);

class OpportunitiesController extends Notifier<Loaded<List<Opportunity>>> {
  @override
  Loaded<List<Opportunity>> build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    return const Loaded<List<Opportunity>>();
  }

  Future<void> refresh() async {
    final r = await ref.read(crmRepositoryProvider).opportunities();
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: value, loaded: true, clearFailure: true, closed: false);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: _gone(failure.status));
    }
  }

  /// The stage is drawn at once and put back when the site refuses.
  Future<WriteOutcome> setStage(String id, String stage) async {
    final before = state.data;
    if (before == null) return const WriteOutcome();
    state = state.copyWith(data: <Opportunity>[for (final o in before) o.id == id ? o.withStage(stage) : o]);
    final r = await ref.read(crmRepositoryProvider).setStage(id, stage);
    if (!ref.mounted) return const WriteOutcome();
    switch (r) {
      case Ok():
        return const WriteOutcome();
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(data: before);
        return WriteOutcome(failure);
    }
  }
}

final opportunitiesProvider = NotifierProvider<OpportunitiesController, Loaded<List<Opportunity>>>(OpportunitiesController.new);

/// One customer with its opportunities.
final customerProvider = NotifierProvider.family<CustomerController, Loaded<Customer>, String>(CustomerController.new);

class CustomerController extends Notifier<Loaded<Customer>> {
  CustomerController(this.id);
  final String id;

  @override
  Loaded<Customer> build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    return const Loaded<Customer>();
  }

  CrmRepository get _repo => ref.read(crmRepositoryProvider);

  Future<void> refresh() async {
    final r = await _repo.customer(id);
    if (!ref.mounted) return;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(data: value, loaded: true, clearFailure: true, closed: false);
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        state = state.copyWith(loaded: true, failure: failure, closed: _gone(failure.status));
    }
  }

  Future<WriteOutcome> update(String name, String? company, String? email, String? phone, String? notes) async {
    final r = await _repo.updateCustomer(id, name, company, email, phone, notes);
    if (!ref.mounted) return const WriteOutcome();
    switch (r) {
      case Ok():
        await refresh();
        unawaited(ref.read(customersProvider.notifier).refresh());
        return const WriteOutcome();
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        return WriteOutcome(failure);
    }
  }

  Future<WriteOutcome> delete() async {
    final r = await _repo.deleteCustomer(id);
    if (!ref.mounted) return const WriteOutcome();
    switch (r) {
      case Ok():
        unawaited(ref.read(customersProvider.notifier).refresh());
        unawaited(ref.read(opportunitiesProvider.notifier).refresh());
        return const WriteOutcome();
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        return WriteOutcome(failure);
    }
  }

  Future<WriteOutcome> addOpportunity(String title, String stage, num? value) async {
    final r = await _repo.createOpportunity(id, title, stage, value);
    if (!ref.mounted) return const WriteOutcome();
    switch (r) {
      case Ok():
        await refresh();
        unawaited(ref.read(opportunitiesProvider.notifier).refresh());
        return const WriteOutcome();
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        return WriteOutcome(failure);
    }
  }

  Future<WriteOutcome> setStage(String oppId, String stage) async {
    final r = await _repo.setStage(oppId, stage);
    if (!ref.mounted) return const WriteOutcome();
    switch (r) {
      case Ok():
        await refresh();
        unawaited(ref.read(opportunitiesProvider.notifier).refresh());
        return const WriteOutcome();
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        return WriteOutcome(failure);
    }
  }
}
