import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../calls/call_ring.dart';
import '../live/live_line.dart';
import 'chat_live.dart';
import 'chat_state.dart';

/// Keeps the chat's catch-up, the site's live line (the ring of a call, F5b) and the outbox running while the app is on screen, and wakes them the moment
/// the person returns to it. A ring goes quiet when the app is left or the person signs out (the live line is not heard then). Wrapped around every
/// screen of a signed-in person.
class ChatLifecycle extends ConsumerStatefulWidget {
  const ChatLifecycle({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<ChatLifecycle> createState() => _ChatLifecycleState();
}

class _ChatLifecycleState extends ConsumerState<ChatLifecycle> with WidgetsBindingObserver {
  // read once, here: dispose may not read a provider
  late final ChatLive _live;
  late final LiveLine _line;
  late final CallRinger _ringer;

  @override
  void initState() {
    super.initState();
    _live = ref.read(chatLiveProvider);
    _line = ref.read(liveLineProvider);
    _ringer = ref.read(callRingerProvider.notifier);
    WidgetsBinding.instance.addObserver(this);
    _live.start();
    _line.start();
    // the outbox is built now, so unsent messages of the last run go out as soon as the screen is there
    unawaited(Future<void>.microtask(() => ref.read(outboxProvider.notifier).flush()));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final live = _live;
    if (state == AppLifecycleState.resumed) {
      live.start();
      _line.start();
      unawaited(live.poke());
      unawaited(ref.read(outboxProvider.notifier).flush());
    } else if (state == AppLifecycleState.paused) {
      live.stop();
      _line.stop();
      _ringer.dismiss();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _live.stop();
    _line.stop();
    // a signed-out person's ring goes quiet; after this frame, as a provider may not change while the tree is being built
    unawaited(Future<void>.microtask(_ringer.dismiss));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
