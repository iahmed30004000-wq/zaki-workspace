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

/// The bar of the signed-in app. It wraps only the four top places: a conversation, a space or a task opens over it, full screen. It floats in glass
/// (`GlassTabBar`) and the place scrolls behind it: the screens under it read their bottom padding from `MediaQuery`, which holds the bar.
class NavShell extends ConsumerWidget {
  const NavShell({super.key, required this.path, required this.child});
  final String path;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // the badge on the chat: how many chats have something unread (a muted one is quiet)
    final unreadChats = ref.watch(chatListProvider.select((s) => s.rows.where((r) => r.hasUnread && !r.muted && !r.archivedByMe).length));
    return Scaffold(
      extendBody: true,
      body: child,
      bottomNavigationBar: GlassTabBar(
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
    );
  }
}
