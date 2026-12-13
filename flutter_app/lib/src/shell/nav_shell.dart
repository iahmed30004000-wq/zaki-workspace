import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../chat/chat_state.dart';
import '../i18n/i18n.dart';

/// The four places of the bar at the bottom, in the order the person reads them (the first is on the right): the chat, the day, my tasks, more.
const List<({String path, String label, IconData icon, IconData selectedIcon})> navPlaces = <({String path, String label, IconData icon, IconData selectedIcon})>[
  (path: '/', label: 'nav.place.chat', icon: Icons.chat_bubble_outline, selectedIcon: Icons.chat_bubble),
  (path: '/today', label: 'nav.place.today', icon: Icons.wb_sunny_outlined, selectedIcon: Icons.wb_sunny),
  (path: '/tasks', label: 'nav.tab.myWork', icon: Icons.check_circle_outline, selectedIcon: Icons.check_circle),
  (path: '/me', label: 'nav.tab.more', icon: Icons.menu, selectedIcon: Icons.menu),
];

/// Which place a path belongs to (pure: a test pins it). A path outside the four is the first.
int navIndexOf(String path) {
  final i = navPlaces.indexWhere((p) => p.path == path);
  return i < 0 ? 0 : i;
}

/// The bar of the signed-in app. It wraps only the four top places: a conversation, a space or a task opens over it, full screen.
class NavShell extends ConsumerWidget {
  const NavShell({super.key, required this.path, required this.child});
  final String path;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // the badge on the chat: how many chats have something unread (a muted one is quiet)
    final unreadChats = ref.watch(chatListProvider.select((s) => s.rows.where((r) => r.hasUnread && !r.muted && !r.archivedByMe).length));
    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        key: const Key('nav-bar'),
        selectedIndex: navIndexOf(path),
        onDestinationSelected: (i) => context.go(navPlaces[i].path),
        destinations: <Widget>[
          for (final p in navPlaces)
            NavigationDestination(
              key: Key('nav-${p.path == '/' ? 'chat' : p.path.substring(1)}'),
              icon: _badged(p.icon, p.path == '/' ? unreadChats : 0),
              selectedIcon: _badged(p.selectedIcon, p.path == '/' ? unreadChats : 0),
              label: tr(p.label),
            ),
        ],
      ),
    );
  }

  Widget _badged(IconData icon, int count) => count > 0 ? Badge(label: Text('$count'), child: Icon(icon)) : Icon(icon);
}
