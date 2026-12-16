import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../account/account_state.dart';
import '../../theme/palettes.g.dart' show themeOf;
import '../../auth/session.dart';
import '../../chat/chat_state.dart';
import '../../chat/ui/avatar.dart';
import '../../chat/ui/new_chat_sheet.dart';
import '../../crash/crash_reporter.dart' show appInfoProvider;
import '../../i18n/i18n.dart';
import '../../net/api_result.dart';
import '../../shell/router.dart';
import '../../shell/top_bar.dart' show lastDarkThemeProvider, themeToggleTarget;
import '../../theme/zk_theme.dart';

/// Whether the ☰ panel is open.
class MenuOpen extends Notifier<bool> {
  @override
  bool build() => false;
  void open() => state = true;
  void close() => state = false;
}

final menuOpenProvider = NotifierProvider<MenuOpen, bool>(MenuOpen.new);

const double menuDrawerWidth = 300;

/// THE ☰ PANEL (picture 02): it slides in from the left in 180 ms over a dimmed window; a click on the dim, or Esc, closes it. The account on top (the picture,
/// the name, the username), then Telegram's lines — My Profile · New Group · Contacts · Saved Messages · Settings · Night Mode (a switch) — and the places
/// the program has besides chats (today, work, library); the version at the foot. «Change Emoji Status», «New Channel», «Calls» and «News» have no door
/// on the site and are not drawn.
class MenuDrawer extends ConsumerWidget {
  const MenuDrawer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(menuOpenProvider);
    final c = ref.zk;
    return Stack(children: <Widget>[
      // the rest of the window dims (and a click on it closes the panel)
      Positioned.fill(
        child: IgnorePointer(
          ignoring: !open,
          child: GestureDetector(
            key: const Key('menu-scrim'),
            behavior: HitTestBehavior.opaque,
            onTap: () => ref.read(menuOpenProvider.notifier).close(),
            child: AnimatedOpacity(duration: const Duration(milliseconds: 180), curve: Curves.easeOut, opacity: open ? 1 : 0, child: const ColoredBox(color: Color(0x73000000))),
          ),
        ),
      ),
      AnimatedPositioned(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        left: open ? 0 : -menuDrawerWidth - 24,
        top: 0,
        bottom: 0,
        width: menuDrawerWidth,
        child: Material(
          key: const Key('menu-drawer'),
          color: c.surface1,
          elevation: open ? 16 : 0,
          child: open ? const _Body() : const SizedBox.shrink(),
        ),
      ),
    ]);
  }
}

class _Body extends ConsumerWidget {
  const _Body();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final me = ref.watch(sessionProvider.select((s) => s.me));
    final info = ref.watch(appInfoProvider);
    final dark = ref.zkTheme.dark;
    final router = ref.read(routerProvider);
    void go(String path) {
      ref.read(menuOpenProvider.notifier).close();
      router.go(path);
    }

    Future<void> saved() async {
      ref.read(menuOpenProvider.notifier).close();
      final r = await ref.read(chatRepositoryProvider).openSaved();
      if (r is Ok<String>) router.go('/chat/${r.value}');
    }

    Future<void> newGroup() async {
      ref.read(menuOpenProvider.notifier).close();
      final id = await showNewChatSheet(context);
      if (id != null) router.go('/chat/$id');
    }

    Future<void> night() async {
      final err = await toggleNight(ref);
      if (err != null && context.mounted) ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(err)));
    }

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
        Container(
          color: Color.alphaBlend(const Color(0x1F000000), c.surface1),
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            ZkAvatar(name: me?.name ?? '', url: me?.avatarUrl, size: 56),
            const SizedBox(height: 10),
            Text(me?.name ?? '', key: const Key('menu-name'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.fg)),
            if ((me?.username ?? '').isNotEmpty) Text('@${me!.username}', style: TextStyle(fontSize: 13, color: c.fgMuted)),
          ]),
        ),
        const SizedBox(height: 6),
        _Item(key: const Key('menu-profile'), icon: Icons.account_circle_outlined, label: tr('desktop.menu.profile'), onTap: () => go('/account')),
        _Item(key: const Key('menu-group'), icon: Icons.group_add_outlined, label: tr('desktop.menu.new_group'), onTap: () => unawaited(newGroup())),
        _Item(key: const Key('menu-contacts'), icon: Icons.person_outline_rounded, label: tr('desktop.menu.contacts'), onTap: () => go('/people')),
        _Item(key: const Key('menu-saved'), icon: Icons.bookmark_border_rounded, label: tr('desktop.menu.saved'), onTap: () => unawaited(saved())),
        Divider(height: 12, color: c.border),
        _Item(key: const Key('menu-today'), icon: Icons.today_outlined, label: tr('desktop.menu.today'), onTap: () => go('/today')),
        _Item(key: const Key('menu-work'), icon: Icons.checklist_rounded, label: tr('desktop.menu.work'), onTap: () => go('/tasks')),
        _Item(key: const Key('menu-library'), icon: Icons.local_library_outlined, label: tr('desktop.menu.library'), onTap: () => go('/files')),
        Divider(height: 12, color: c.border),
        _Item(key: const Key('menu-settings'), icon: Icons.settings_outlined, label: tr('desktop.menu.settings'), onTap: () => go('/me')),
        _Item(
          key: const Key('menu-night'),
          icon: Icons.dark_mode_outlined,
          label: tr('desktop.menu.night'),
          onTap: () => unawaited(night()),
          trailing: IgnorePointer(child: Switch(key: const Key('menu-night-switch'), value: dark, onChanged: (_) {})),
        ),
        const Spacer(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
          child: Text(tr('desktop.menu.version', <String, Object?>{'version': info.version}), key: const Key('menu-version'), style: TextStyle(fontSize: 12, color: c.fgMuted)),
        ),
      ]),
    );
  }
}

class _Item extends ConsumerStatefulWidget {
  const _Item({super.key, required this.icon, required this.label, required this.onTap, this.trailing});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  ConsumerState<_Item> createState() => _ItemState();
}

class _ItemState extends ConsumerState<_Item> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          height: 44,
          color: _hover ? c.fg.withValues(alpha: 0.07) : const Color(0x00000000),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(children: <Widget>[
            Icon(widget.icon, size: 22, color: c.fgMuted),
            const SizedBox(width: 18),
            Expanded(child: Text(widget.label, style: TextStyle(fontSize: 15, color: c.fg))),
            ?widget.trailing,
          ]),
        ),
      ),
    );
  }
}

/// «Night Mode»: the other theme for the person, as the bar's switch does it (`POST /api/me/theme`), and the program follows at once. Null when it went through,
/// otherwise the words of why not.
Future<String?> toggleNight(WidgetRef ref) async {
  final now = ref.read(themeKeyProvider);
  final target = themeToggleTarget(now, ref.read(lastDarkThemeProvider));
  if (themeOf(now).dark) ref.read(lastDarkThemeProvider.notifier).remember(now);
  final session = ref.read(sessionProvider.notifier);
  final r = await ref.read(accountRepositoryProvider).setTheme(target);
  switch (r) {
    case Ok<void>():
      session.rememberTheme(target);
      return null;
    case Err<void>(:final failure):
      if (failure.signedOut) {
        unawaited(session.expired(failure));
        return null;
      }
      return failure.message;
  }
}
