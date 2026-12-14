import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../chat/chat_state.dart';
import '../i18n/i18n.dart';
import '../theme/glass_tabs.dart';

/// The four places of the bar at the bottom, in the order the person reads them (the first is on the right): the chat, the day, my tasks, more.
const List<({String path, String label, IconData icon, IconData selectedIcon})> navPlaces = <({String path, String label, IconData icon, IconData selectedIcon})>[
  (path: '/', label: 'nav.place.chat', icon: Icons.chat_bubble_outline_rounded, selectedIcon: Icons.chat_bubble_rounded),
  (path: '/today', label: 'nav.place.today', icon: Icons.wb_sunny_outlined, selectedIcon: Icons.wb_sunny_rounded),
  (path: '/tasks', label: 'nav.tab.myWork', icon: Icons.check_circle_outline_rounded, selectedIcon: Icons.check_circle_rounded),
  (path: '/me', label: 'nav.tab.more', icon: Icons.menu_rounded, selectedIcon: Icons.menu_rounded),
];

/// Which place a path belongs to (pure: a test pins it). A path outside the four is the first.
int navIndexOf(String path) {
  final i = navPlaces.indexWhere((p) => p.path == path);
  return i < 0 ? 0 : i;
}

/// Counts the popups open on the navigator of the four places (a menu, a dialog, the list of a dropdown). The bar is drawn ABOVE that navigator, so
/// without this it covered the foot of a popup and caught the taps meant for it. The places' own sheets («رسالة جديدة», the filter, «مهمة جديدة»)
/// open over the whole app instead, where the keyboard and the phone's bar are measured and no room of the bar is kept under them (the review of
/// step 7a); this guards whatever still opens on the places' navigator. A popup counts from the moment it is pushed until its last frame on screen
/// ([TransitionRoute.completed]), and the count is settled after the frame: a route may come and go while the navigator builds.
class PopupWatch extends NavigatorObserver {
  /// How many are open.
  final ValueNotifier<int> open = ValueNotifier<int>(0);
  int _count = 0;
  bool _scheduled = false;
  bool _disposed = false;

  void _change(int by) {
    _count = math.max(0, _count + by);
    if (_scheduled || _disposed) return;
    _scheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      // the router may be gone by then (signed out, the app closed): a sheet that closes with it tells nobody
      if (!_disposed) open.value = _count;
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  /// With the router that owns it.
  void dispose() {
    _disposed = true;
    open.dispose();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is! PopupRoute<dynamic>) return;
    _change(1);
    route.completed.whenComplete(() => _change(-1));
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (newRoute is! PopupRoute<dynamic>) return;
    _change(1);
    newRoute.completed.whenComplete(() => _change(-1));
  }
}

/// The bar of the signed-in app. It wraps only the four top places: a conversation, a space or a task opens over it, full screen. It floats in glass
/// (`GlassTabBar`) and the place scrolls behind it: the screens under it read their bottom padding from `MediaQuery`, which holds the bar. While a
/// sheet of the four places is open ([PopupWatch]) the bar steps aside — not painted and not touchable, its room kept so nothing behind moves.
class NavShell extends ConsumerWidget {
  const NavShell({super.key, required this.path, required this.child, this.popups});
  final String path;
  final Widget child;

  /// The watch on the places' navigator (router.dart); none in a test that builds the shell alone.
  final PopupWatch? popups;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // the badge on the chat: how many chats have something unread (a muted one is quiet)
    final unreadChats = ref.watch(chatListProvider.select((s) => s.rows.where((r) => r.hasUnread && !r.muted && !r.archivedByMe).length));
    return Scaffold(
      extendBody: true,
      // A place's toast floats above the place's round button and above the bar, never over them (step 7h). Material shows a toast in the
      // outermost Scaffold of its messenger — this frame, which knows the bar but not the place's button — so the places have a messenger of
      // their own, and the bar's room is the bottom that the system keeps for them (`viewPadding`): their page's Scaffold then lays out the
      // round button 16 above the bar and the toast above that button, as the library's page does over the screen's edge. Only Material's
      // Scaffold reads `viewPadding` in the app; everything else reads `padding`, which already holds the bar.
      body: Builder(
        builder: (context) {
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(viewPadding: media.viewPadding.copyWith(bottom: math.max(media.viewPadding.bottom, media.padding.bottom))),
            child: ScaffoldMessenger(child: child),
          );
        },
      ),
      bottomNavigationBar: _StepsAside(
        popups: popups,
        child: GlassTabBar(
          key: const Key('nav-bar'),
          index: navIndexOf(path),
          onPick: (i) => context.go(navPlaces[i].path),
          places: <BarPlace>[
            for (final p in navPlaces)
              (
                key: Key('nav-${p.path == '/' ? 'chat' : p.path.substring(1)}'),
                label: tr(p.label),
                icon: p.icon,
                selectedIcon: p.selectedIcon,
                badge: p.path == '/' ? unreadChats : 0,
              ),
          ],
        ),
      ),
    );
  }
}

/// The bar, or its empty room while a sheet is open.
class _StepsAside extends StatelessWidget {
  const _StepsAside({required this.popups, required this.child});
  final PopupWatch? popups;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final watch = popups;
    if (watch == null) return child;
    return ValueListenableBuilder<int>(
      valueListenable: watch.open,
      child: child,
      builder: (context, open, bar) => Visibility(key: const Key('nav-bar-room'), visible: open == 0, maintainSize: true, maintainAnimation: true, maintainState: true, child: bar!),
    );
  }
}
