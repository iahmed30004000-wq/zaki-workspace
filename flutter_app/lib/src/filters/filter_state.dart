import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session.dart';
import '../providers.dart';
import 'list_filter.dart';

/// Lists whose search text is never written to the phone (private chats, colleagues, customers).
bool keepsQuery(String key) => !(key == 'chats' || key == 'people' || key == 'documents' || key == 'approvals' || key == 'notifications' || key == 'departments' || key.startsWith('crm'));

/// The filter of one list, kept between openings (`filter:<list>` in the phone's kept copies; a sign-out clears them with everything else).
class FilterController extends Notifier<ListFilter> {
  FilterController(this.key);
  final String key;
  bool _touched = false;

  @override
  ListFilter build() {
    ref.watch(sessionProvider.select((s) => s.me?.id));
    _touched = false;
    unawaited(Future<void>.microtask(_load));
    return const ListFilter();
  }

  Future<void> _load() async {
    final raw = await ref.read(kvStoreProvider).read('filter:$key');
    if (!ref.mounted || _touched) return;
    state = ListFilter.fromJson(raw);
  }

  void set(ListFilter f) {
    _touched = true;
    state = f;
    // ⚠️ What a person types may be a name from a private chat or a customer: only the CHOICES are kept for those lists. 🔧 The text goes back to empty at the next opening.
    final kept = keepsQuery(key) ? f : f.copyWith(query: '');
    unawaited(ref.read(kvStoreProvider).write('filter:$key', kept.toJson()));
  }

  void clear() => set(const ListFilter());

  /// Everything but the search text (the «مسح» of the warning).
  void clearChoices() => set(ListFilter(query: state.query));
}

final filterProvider = NotifierProvider.family<FilterController, ListFilter, String>(FilterController.new);
