import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../chat/chat_state.dart';
import '../desktop/layout/pane.dart';
import '../chat/ui/chat_list_screen.dart' show ChatListMetrics, NewChatButton;
import '../files/files_state.dart' show libraryProvider;
import '../files/ui/library_screen.dart' show LibraryLook, LibraryUploadButton, libraryCanUpload;
import '../i18n/i18n.dart';
import '../theme/glass.dart' show floatingMotion;
import '../files/ui/library_tabs.dart';
import '../theme/glass_tabs.dart';
import '../theme/zk_theme.dart' show toastRoom;
import '../work/ui/today_screen.dart' show TodayLook, TodayNewTaskButton, todayQuickAdd;
import '../work/work_state.dart' show todayProvider;
import 'places_state.dart';
import 'top_bar.dart';

/// The six places of the bar at the bottom, in the site's order (`PLACES_V1`, src/lib/nav/places.ts) as the person reads them (the first is on the right): the
/// day, the chat, the work, the library, «نتفرّج سوا», the administration. «الإدارة» opens the list of everything else («المزيد» of the app: the
/// account, the departments, the people…) until each place has its tabs. Icons: the site's own (lucide's house, message-circle, list-checks, library,
/// clapperboard, building-2), the nearest of Material's outlined set.
const List<({String path, String label, IconData icon, IconData selectedIcon})> navPlaces = <({String path, String label, IconData icon, IconData selectedIcon})>[
  (path: '/today', label: 'nav.place.today', icon: Icons.home_outlined, selectedIcon: Icons.home_outlined),
  (path: '/', label: 'nav.place.chat', icon: Icons.chat_bubble_outline_rounded, selectedIcon: Icons.chat_bubble_outline_rounded),
  (path: '/tasks', label: 'nav.place.work', icon: Icons.checklist_rounded, selectedIcon: Icons.checklist_rounded),
  (path: '/files', label: 'nav.place.library', icon: Icons.library_books_outlined, selectedIcon: Icons.library_books_outlined),
  (path: '/watch', label: 'nav.place.watch', icon: Icons.movie_creation_outlined, selectedIcon: Icons.movie_creation_outlined),
  (path: '/me', label: 'nav.place.admin', icon: Icons.apartment_outlined, selectedIcon: Icons.apartment_outlined),
];

/// The site's place keys (`PlaceKey`, src/lib/nav/places.ts) the bar's paths stand for. «المزيد» (`/me`) is the app's own list of everything else and is
/// always drawn.
const Map<String, String> navPlaceKeys = <String, String>{'/today': 'today', '/': 'chat', '/tasks': 'work', '/files': 'library', '/watch': 'watch'};

/// The places of the bar for the person (pure: a test pins it): the six, minus a place the site does not offer them — no right to it, or its feature
/// switched off by the company — as the site's own bar leaves it out. [offered] null (the answer is not there: an older server, the line down, not
/// read yet) draws all six, so a failure never takes a place away.
List<({String path, String label, IconData icon, IconData selectedIcon})> visibleNavPlaces(Set<String>? offered) => <({String path, String label, IconData icon, IconData selectedIcon})>[
      for (final p in navPlaces)
        if (offered == null || navPlaceKeys[p.path] == null || offered.contains(navPlaceKeys[p.path])) p,
    ];

/// Which place a path belongs to (pure: a test pins it). A path outside the places is the first.
int navIndexOf(String path, [List<({String path, String label, IconData icon, IconData selectedIcon})>? places]) {
  // the tabs of the library place (files · documents · products) are that place
  final place = libraryTabPaths.contains(path) ? '/files' : path;
  final i = (places ?? navPlaces).indexWhere((p) => p.path == place);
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

/// The bar of the signed-in app. It wraps only the six top places: a conversation, a space or a task opens over it, full screen. It is the site's flat
/// strip (`GlassTabBar`) and the place ends above it: the screens under it read their bottom padding from `MediaQuery`, which holds the bar. While a
/// sheet of the places is open ([PopupWatch]) the bar steps aside — not painted and not touchable, its room kept so nothing behind moves.
///
/// The round button of the place on screen («جديد», «مهمة جديدة») stands in this frame's floating place, 16 above the bar (step 7h). Material floats a
/// toast above the floating place and the bar of the Scaffold that shows it, and the app's one messenger shows every toast of the places here: the
/// place's own, and the one a page over the places sent before the person came back. A second messenger for the places (the step's first answer)
/// let two toasts stand at once, froze a toast while a page covered the places and died with them (the independent review of step 7h).
class NavShell extends ConsumerWidget {
  const NavShell({super.key, required this.path, required this.child, this.popups});
  final String path;
  final Widget child;

  /// The watch on the places' navigator (router.dart); none in a test that builds the shell alone.
  final PopupWatch? popups;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // inside the Windows program's pane the places have no bar of their own: the rail and the ☰ menu are the way around
    if (ref.watch(inPaneProvider)) return child;
    // the badge on the chat: how many chats have something unread (a muted one is quiet)
    final unreadChats = ref.watch(chatListProvider.select((s) => s.rows.where((r) => r.hasUnread && !r.muted && !r.archivedByMe).length));
    final away = MediaQuery.viewInsetsOf(context).bottom > 0;
    final shown = visibleNavPlaces(ref.watch(offeredPlacesProvider).asData?.value);
    return Scaffold(
      extendBody: true,
      // the site's bar over every place (under the status bar); the place under it has the status bar's room taken out, it is the bar's. While the
      // keyboard is up the bar is away and the status bar's room is the place's again. The bar steps aside with the bottom bar while a popup of the places is open.
      // the Builder: the place reads the Scaffold's own measures (the bar's room at the foot), not the ones above it
      body: Column(children: <Widget>[
        _StepsAside(popups: popups, room: const Key('top-bar-room'), child: SiteTopBar(away: away)),
        Expanded(child: Builder(builder: (inner) => MediaQuery.removePadding(context: inner, removeTop: !away, child: child))),
      ]),
      floatingActionButton: _placeButton(context, ref),
      floatingActionButtonAnimator: floatingMotion(context),
      bottomNavigationBar: _StepsAside(
        popups: popups,
        room: const Key('nav-bar-room'),
        child: GlassTabBar(
          key: const Key('nav-bar'),
          index: navIndexOf(path, shown),
          onPick: (i) => context.go(shown[i].path),
          places: <BarPlace>[
            for (final p in shown)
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

  /// «جديد» on the chat, «مهمة جديدة» on «اليوم» when the person may add, «رفع ملف» on the library when it is open, nothing on the others (each its own, so Material lets one go and grows
  /// the other when the person changes place). It steps aside with the bar while a popup of the places is open, its room kept: the toast does not
  /// move. And it leaves the floating place while the room above it cannot hold a toast ([roomForPlaceButton]: a phone lying down with the keyboard
  /// up), so the toast stands above the keyboard, on screen; it is kept alive meanwhile (`Offstage`), so what it opened still finishes, and it
  /// takes no focus.
  Widget? _placeButton(BuildContext context, WidgetRef ref) {
    final (Widget? button, double size) = switch (path) {
      '/' => (const NewChatButton(), ChatListMetrics.fab),
      '/today' => switch (ref.watch(todayProvider.select(todayQuickAdd))) {
          final quick? => (TodayNewTaskButton(quick: quick), TodayLook.fab),
          null => (null, 0.0),
        },
      '/files' => ref.watch(libraryProvider.select(libraryCanUpload)) ? (const LibraryUploadButton(), LibraryLook.upload) : (null, 0.0),
      _ => (null, 0.0),
    };
    if (button == null) return null;
    final room = roomForPlaceButton(MediaQuery.of(context), Theme.of(context), size);
    // out of the floating place it takes no focus either: a keyboard or a switch moving through the screen never lands on what is not there
    // (`Offstage` hides it from the eye, the taps and the reader, not from focus; the last look at step 7h)
    return ExcludeFocus(
      key: ValueKey<String>('place-button $path'),
      excluding: !room,
      child: Offstage(offstage: !room, child: _StepsAside(popups: popups, room: const Key('place-button-room'), child: button)),
    );
  }
}

/// Whether the room above a round button of [size] in the floating place holds a toast of two lines at the person's text size, under the status
/// bar. Material floats a toast above the round button, and with no room there the toast goes off the top of the screen: a phone lying down, the
/// keyboard up (the independent review of step 7h). The floating place ends above the keyboard, or above the bar — its own height over the
/// phone's bar. Pure.
bool roomForPlaceButton(MediaQueryData media, ThemeData theme, double size) {
  final floor = media.size.height - math.max(media.viewInsets.bottom, GlassTabBar.height + media.padding.bottom);
  final top = floor - kFloatingActionButtonMargin - size;
  return top - media.padding.top >= toastRoom(theme, media.textScaler, lines: 2);
}

/// The bar or the place's round button, or its empty [room] while a popup of the places is open.
class _StepsAside extends StatelessWidget {
  const _StepsAside({required this.popups, required this.room, required this.child});
  final PopupWatch? popups;
  final Key room;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final watch = popups;
    if (watch == null) return child;
    return ValueListenableBuilder<int>(
      valueListenable: watch.open,
      child: child,
      builder: (context, open, it) => Visibility(key: room, visible: open == 0, maintainSize: true, maintainAnimation: true, maintainState: true, child: it!),
    );
  }
}
