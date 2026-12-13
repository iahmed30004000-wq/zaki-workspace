import 'dart:async';
import 'dart:math';

import '../net/api_result.dart';
import '../store/kv_store.dart';
import 'chat_models.dart';
import 'chat_repository.dart';

/// A message the person wrote that the server has not confirmed yet. It is kept on the phone (so a closed app or a dead network loses nothing) and sent with
/// its [clientId]: the server answers the same id twice with the same message, so a send that was received but whose answer was lost never arrives twice.
class OutboxItem {
  const OutboxItem({
    required this.clientId,
    required this.conversationId,
    required this.body,
    required this.createdAt,
    this.replyToId,
    this.attachmentIds = const <String>[],
    this.failed = false,
    this.reason,
    this.attempts = 0,
  });

  final String clientId;
  final String conversationId;
  final String body;
  final DateTime createdAt;
  final String? replyToId;
  final List<String> attachmentIds;

  /// The server refused it for good (not a lost connection): the person decides — retry, copy, edit, delete.
  final bool failed;

  /// The dictionary key of the sentence saying why (`outbox.reason.*`).
  final String? reason;
  final int attempts;

  OutboxItem copyWith({bool? failed, String? reason, int? attempts, bool clearReason = false}) => OutboxItem(
        clientId: clientId,
        conversationId: conversationId,
        body: body,
        createdAt: createdAt,
        replyToId: replyToId,
        attachmentIds: attachmentIds,
        failed: failed ?? this.failed,
        reason: clearReason ? null : (reason ?? this.reason),
        attempts: attempts ?? this.attempts,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'clientId': clientId,
        'conversationId': conversationId,
        'body': body,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'replyToId': replyToId,
        'attachmentIds': attachmentIds,
        'failed': failed,
        'reason': reason,
        'attempts': attempts,
      };

  static OutboxItem? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final clientId = raw['clientId'];
    final conversationId = raw['conversationId'];
    if (clientId is! String || conversationId is! String) return null;
    return OutboxItem(
      clientId: clientId,
      conversationId: conversationId,
      body: raw['body'] is String ? raw['body'] as String : '',
      createdAt: DateTime.tryParse(raw['createdAt'] is String ? raw['createdAt'] as String : '') ?? DateTime.now().toUtc(),
      replyToId: raw['replyToId'] is String ? raw['replyToId'] as String : null,
      attachmentIds: raw['attachmentIds'] is List ? <String>[for (final e in raw['attachmentIds'] as List) if (e is String) e] : const <String>[],
      failed: raw['failed'] == true,
      reason: raw['reason'] is String ? raw['reason'] as String : null,
      attempts: raw['attempts'] is num ? (raw['attempts'] as num).toInt() : 0,
    );
  }
}

/// The dictionary key of the sentence for a refusal that will not pass by retrying; null: a lost connection or a busy server, the message waits and goes again.
String? permanentReason(ApiFailure f) {
  if (f.offline) return null;
  final status = f.status ?? 0;
  if (status == 401) return null; // the session is being re-checked; the message waits
  if (status == 403) return 'outbox.reason.forbidden';
  if (status == 404 || status == 410) return 'outbox.reason.gone';
  if (status == 400 || status == 413 || status == 422) return 'outbox.reason.invalid';
  return null;
}

/// How long to wait before the next try, by how many failed: 2 s, 4 s, 8 s ... never more than a minute.
Duration retryDelay(int attempts) => Duration(seconds: min(60, 2 << min(attempts, 5)));

String newClientId([Random? random]) {
  final r = random ?? Random.secure();
  String hex(int n) => List<String>.generate(n, (_) => r.nextInt(16).toRadixString(16)).join();
  return '${hex(8)}-${hex(4)}-4${hex(3)}-${(8 + r.nextInt(4)).toRadixString(16)}${hex(3)}-${hex(12)}';
}

/// The queue of unsent messages, kept in order, persisted after every change, sent one at a time so messages of one conversation never swap places.
class Outbox {
  Outbox({required this.repo, required this.store, this.onSent, this.onChanged, this.maxItems = 200});

  static const String storeKey = 'outbox';

  final ChatRepository repo;
  final KvStore store;
  final int maxItems;

  /// A send was confirmed: the server's copy of the message.
  final void Function(String conversationId, Message message)? onSent;
  final void Function(List<OutboxItem> items)? onChanged;

  final List<OutboxItem> _items = <OutboxItem>[];
  bool _flushing = false;

  /// Something was added or retried while a pass was on its way: another pass follows, so nothing waits for a timer it does not need.
  bool _again = false;
  Timer? _timer;
  bool _disposed = false;

  List<OutboxItem> get items => List<OutboxItem>.unmodifiable(_items);
  bool get isFull => _items.length >= maxItems;

  Future<void> load() async {
    final raw = await store.read(storeKey);
    _items.clear();
    if (raw is List) {
      for (final e in raw) {
        final item = OutboxItem.fromJson(e);
        if (item != null) _items.add(item);
      }
    }
    _changed(save: false);
  }

  void _changed({bool save = true}) {
    if (save) unawaited(store.write(storeKey, _items.map((e) => e.toJson()).toList()));
    onChanged?.call(items);
  }

  /// Puts a message in the queue and starts sending. False when the queue is full (`outbox.full`).
  bool enqueue(OutboxItem item) {
    if (isFull) return false;
    _items.add(item);
    _changed();
    unawaited(flush());
    return true;
  }

  /// A failed message tried again at once.
  void retry(String clientId) {
    final i = _items.indexWhere((e) => e.clientId == clientId);
    if (i < 0) return;
    _items[i] = _items[i].copyWith(failed: false, attempts: 0, clearReason: true);
    _changed();
    unawaited(flush());
  }

  void remove(String clientId) {
    _items.removeWhere((e) => e.clientId == clientId);
    _changed();
  }

  /// Sends what waits, in order. A conversation whose send met a lost connection waits (the rest of ITS messages must not overtake it); the others go on.
  Future<void> flush() async {
    if (_disposed) return;
    if (_flushing) {
      _again = true;
      return;
    }
    _flushing = true;
    _timer?.cancel();
    var retryNeeded = false;
    try {
      do {
        _again = false;
        retryNeeded = await _pass();
      } while (_again && !_disposed);
    } finally {
      _flushing = false;
    }
    if (retryNeeded && !_disposed) {
      final worst = _items.where((e) => !e.failed).fold<int>(0, (m, e) => max(m, e.attempts));
      _timer = Timer(retryDelay(max(0, worst - 1)), () => unawaited(flush()));
    }
  }

  /// One pass over the queue. True when a conversation was held back by a lost connection (a retry is due).
  Future<bool> _pass() async {
    var retryNeeded = false;
    final blocked = <String>{};
    for (final item in List<OutboxItem>.of(_items)) {
      if (_disposed) return false;
      if (item.failed || blocked.contains(item.conversationId)) continue;
      if (!_items.any((e) => e.clientId == item.clientId)) continue; // deleted while another was on its way
      final r = await repo.send(item.conversationId, clientId: item.clientId, body: item.body.isEmpty ? null : item.body, replyToId: item.replyToId, attachmentIds: item.attachmentIds);
      final index = _items.indexWhere((e) => e.clientId == item.clientId);
      if (r is Ok<Message>) {
        if (index >= 0) _items.removeAt(index);
        onSent?.call(item.conversationId, r.value);
        _changed();
        continue;
      }
      final failure = (r as Err<Message>).failure;
      final reason = permanentReason(failure);
      if (index < 0) continue;
      if (reason != null) {
        // a refusal that retrying cannot change: the message stays, marked, for the person to decide
        _items[index] = _items[index].copyWith(failed: true, reason: reason);
      } else {
        final attempts = _items[index].attempts + 1;
        // a server that keeps failing (5xx) is given up on after a while; a lost connection is never given up on
        if (!failure.offline && failure.status != null && failure.status! >= 500 && attempts >= 8) {
          _items[index] = _items[index].copyWith(failed: true, reason: 'outbox.reason.other', attempts: attempts);
        } else {
          _items[index] = _items[index].copyWith(attempts: attempts);
          blocked.add(item.conversationId);
          retryNeeded = true;
        }
      }
      _changed();
    }
    return retryNeeded;
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
  }
}
