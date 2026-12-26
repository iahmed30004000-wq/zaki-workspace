import 'package:flutter_riverpod/flutter_riverpod.dart';

enum ConvIntentKind { search, call }

/// Something the info panel (or a shortcut) asks of the conversation that is open in the pane: its own search, a call. The conversation listens and does it;
/// [serial] makes the same ask twice two asks.
class ConvIntent {
  const ConvIntent(this.id, this.kind, this.serial);
  final String id;
  final ConvIntentKind kind;
  final int serial;
}

class ConvIntents extends Notifier<ConvIntent?> {
  int _n = 0;

  @override
  ConvIntent? build() => null;

  void send(String id, ConvIntentKind kind) => state = ConvIntent(id, kind, ++_n);
}

final convIntentProvider = NotifierProvider<ConvIntents, ConvIntent?>(ConvIntents.new);
