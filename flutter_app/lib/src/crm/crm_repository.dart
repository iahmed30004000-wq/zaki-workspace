import '../chat/json.dart';
import '../net/api_result.dart';
import '../net/workspace_api.dart';
import 'crm_models.dart';

class CrmRepository {
  const CrmRepository(this.api);
  final WorkspaceApi api;

  Future<ApiResult<List<Customer>>> customers() async {
    final r = await api.getJson('/api/crm/customers');
    return switch (r) { Ok(:final value) => Ok<List<Customer>>(listOfMaps(value, 'customers').map(Customer.new).toList(growable: false)), Err(:final failure) => Err<List<Customer>>(failure) };
  }

  Future<ApiResult<List<Opportunity>>> opportunities() async {
    final r = await api.getJson('/api/crm/opportunities');
    return switch (r) { Ok(:final value) => Ok<List<Opportunity>>(listOfMaps(value, 'opportunities').map(Opportunity.new).toList(growable: false)), Err(:final failure) => Err<List<Opportunity>>(failure) };
  }

  Future<ApiResult<Customer>> customer(String id) async {
    final r = await api.getJson('/api/crm/customers/$id');
    return switch (r) { Ok(:final value) => Ok<Customer>(Customer(mapOf(value, 'customer') ?? const <String, dynamic>{})), Err(:final failure) => Err<Customer>(failure) };
  }

  Map<String, Object?> _customerBody(String name, String? company, String? email, String? phone, String? notes) => <String, Object?>{'name': name.trim(), 'company': _nullIfEmpty(company), 'email': _nullIfEmpty(email), 'phone': _nullIfEmpty(phone), 'notes': _nullIfEmpty(notes)};

  String? _nullIfEmpty(String? s) => s == null || s.trim().isEmpty ? null : s.trim();

  Future<ApiResult<Customer>> createCustomer(String name, String? company, String? email, String? phone, String? notes) async {
    final r = await api.sendJson('POST', '/api/crm/customers', body: _customerBody(name, company, email, phone, notes));
    return switch (r) { Ok(:final value) => Ok<Customer>(Customer(mapOf(value, 'customer') ?? const <String, dynamic>{})), Err(:final failure) => Err<Customer>(failure) };
  }

  Future<ApiResult<void>> updateCustomer(String id, String name, String? company, String? email, String? phone, String? notes) async {
    final r = await api.sendJson('PATCH', '/api/crm/customers/$id', body: _customerBody(name, company, email, phone, notes));
    return switch (r) { Ok() => const Ok<void>(null), Err(:final failure) => Err<void>(failure) };
  }

  Future<ApiResult<void>> deleteCustomer(String id) async {
    final r = await api.sendJson('DELETE', '/api/crm/customers/$id');
    return switch (r) { Ok() => const Ok<void>(null), Err(:final failure) => Err<void>(failure) };
  }

  /// [value] is sent only when the person typed one; the site refuses it (`crm.prices_denied`) without the prices permission.
  Future<ApiResult<void>> createOpportunity(String customerId, String title, String stage, num? value) async {
    final r = await api.sendJson('POST', '/api/crm/opportunities', body: <String, Object?>{'customerId': customerId, 'title': title.trim(), 'stage': stage, 'value': ?value});
    return switch (r) { Ok() => const Ok<void>(null), Err(:final failure) => Err<void>(failure) };
  }

  Future<ApiResult<void>> setStage(String id, String stage) async {
    final r = await api.sendJson('PATCH', '/api/crm/opportunities/$id', body: <String, Object?>{'stage': stage});
    return switch (r) { Ok() => const Ok<void>(null), Err(:final failure) => Err<void>(failure) };
  }
}
