import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'chat_live.dart';
import 'chat_state.dart';

/// Keeps the live line and the outbox running while the app is on screen, and wakes them the moment the person returns to it. Wrapped around every screen
/// of a signed-in person.
class ChatLifecycle extends ConsumerStatefulWidget {
  const ChatLifecycle({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<ChatLifecycle> createState() => _ChatLifecycleState();
}

class _ChatLifecycleState extends ConsumerState<ChatLifecycle> with WidgetsBindingObserver {
  late final ChatLive _live = ref.read(chatLiveProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _live.start();
    // the outbox is built now, so unsent messages of the last run go out as soon as the screen is there
    unawaited(Future<void>.microtask(() => ref.read(outboxProvider.notifier).flush()));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final live = _live;
    if (state == AppLifecycleState.resumed) {
      live.start();
      unawaited(live.poke());
      unawaited(ref.read(outboxProvider.notifier).flush());
    } else if (state == AppLifecycleState.paused) {
      live.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _live.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
