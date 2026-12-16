import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../i18n/i18n.dart';
import 'app_lock.dart';

/// Draws the lock over the app while it is locked, and tells the lock when the app goes to the background and returns. The app underneath stays where it
/// is (nothing is rebuilt), hidden from the screen and from screen readers while locked.
class LockGate extends ConsumerStatefulWidget {
  const LockGate({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<LockGate> createState() => _LockGateState();
}

class _LockGateState extends ConsumerState<LockGate> with WidgetsBindingObserver {
  bool _prompted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ref.read(appLockProvider.notifier).load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final lock = ref.read(appLockProvider.notifier);
    // the phone says «paused»; the Windows program never does: its window going away (minimised, or hidden by the close button to the icon by the clock) is «hidden»
    if (state == AppLifecycleState.paused || (state == AppLifecycleState.hidden && defaultTargetPlatform == TargetPlatform.windows)) lock.wentToBackground();
    if (state == AppLifecycleState.resumed) {
      _prompted = false;
      lock.cameBack();
      // a lock that closed while the window was away asks now that it is back (never while it is hidden: Windows Hello must not pop up over nothing at sign-in)
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final lock = ref.watch(appLockProvider);
    if (!lock.locked) _prompted = false;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    final onScreen = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    if (lock.locked && !_prompted && onScreen) {
      _prompted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(appLockProvider.notifier).unlock(reason: lockWord('reason'));
      });
    }
    return Stack(
      children: <Widget>[
        ExcludeSemantics(excluding: lock.locked, child: widget.child),
        if (lock.locked) const Positioned.fill(child: LockScreen()),
      ],
    );
  }
}

class LockScreen extends ConsumerWidget {
  const LockScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lock = ref.watch(appLockProvider);
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(Icons.lock_outline, size: 48, color: scheme.primary),
                const SizedBox(height: 16),
                Text(tr('applock.title'), style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 8),
                Text(lockWord('reason'), textAlign: TextAlign.center),
                if (lock.failed) ...<Widget>[
                  const SizedBox(height: 12),
                  Text(tr('applock.failed'), style: TextStyle(color: scheme.error)),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () => ref.read(appLockProvider.notifier).unlock(reason: lockWord('reason')),
                  child: Text(lockWord('unlock')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
