import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../account/account_state.dart';
import '../auth/session.dart';
import '../chat/chat_state.dart';
import '../chat/ui/avatar.dart';
import '../chat/ui/new_chat_sheet.dart' show showNewChatSheet;
import '../documents/documents_models.dart' show SpaceChoice;
import '../documents/documents_repository.dart';
import '../i18n/i18n.dart';
import '../net/api_result.dart';
import '../notifications/notifications_state.dart';
import '../providers.dart';
import '../theme/glass.dart' show CountBadge;
import '../theme/palettes.g.dart' show themeOf;
import '../theme/sheets.dart';
import '../theme/zk_theme.dart';
import '../work/ui/today_screen.dart' show openQuickAdd, todayQuickAdd;
import '../work/ui/work_widgets.dart' show toastTo;
import '../work/work_state.dart' show todayProvider;
import 'palette.dart';

/// The numbers of the bar over every place, from the site's phone bar (`src/components/shell/top-bar.tsx`): 44 targets in a row with 6 above and below, the
/// search a line of its own under them, a hairline at the foot. While the keyboard is up the bar is not drawn: the room is the place's.
abstract final class TopBarLook {
  static const double target = 44;
  static const double pad = 6;
  static const double search = 44;
  static const double radius = 12;
  static const double mark = 32;

  /// Under this width the space's name is not drawn (the site hides it under 380).
  static const double nameFrom = 380;

  static const double markGap = 4;
}

/// The name of the space the person is in (`GET /api/workspaces`, the site keeps `currentSpaceId`), or none. Read again when the person changes.
final currentSpaceNameProvider = FutureProvider<String?>((ref) async {
  ref.watch(sessionProvider.select((s) => s.me?.id));
  final r = await DocumentsRepository(ref.watch(workspaceApiProvider)).currentSpace();
  return r is Ok<SpaceChoice?> ? r.value?.name : null;
});

/// The bar over every place (the site's top bar on a phone): the mark (to «اليوم»), the space's name, «ليل / نهار», «؟», the bell with how many are
/// unread, the gold «جديد», the person's avatar (to the account) — and «وين بدك تروح؟» on a line of its own under them.
class SiteTopBar extends ConsumerWidget {
  const SiteTopBar({super.key, this.away = false});

  /// The keyboard is up (read by the frame above the Scaffold: the Scaffold takes the keyboard out of its body's measures): the bar steps out of the way.
  final bool away;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final width = MediaQuery.sizeOf(context).width;
    // the keyboard up, the room is the place's: the bar steps out of the way (a phone lying down has no room for both)
    if (away) return const SizedBox.shrink(key: Key('top-bar-away'));
    final space = ref.watch(currentSpaceNameProvider).asData?.value;
    final me = ref.watch(sessionProvider).me;
    final unread = ref.watch(notificationsProvider.select((s) => s.data?.unreadCount ?? 0));
    return Container(
      key: const Key('top-bar'),
      decoration: BoxDecoration(color: c.surface, border: Border(bottom: BorderSide(color: c.border, width: 1))),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, TopBarLook.pad, 6, TopBarLook.pad),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                children: <Widget>[
                  _Target(
                    itemKey: const Key('top-mark'),
                    label: tr('nav.place.today'),
                    onTap: () => context.go('/today'),
                    child: Image.asset('assets/brand/logo-192.png', width: TopBarLook.mark, height: TopBarLook.mark, excludeFromSemantics: true),
                  ),
                  if (width >= TopBarLook.nameFrom && space != null && space.isNotEmpty)
                    Flexible(
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(start: TopBarLook.markGap),
                        child: Text(space, key: const Key('top-space'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fg)),
                      ),
                    ),
                  const Spacer(),
                  const _ThemeSwitch(),
                  _Target(itemKey: const Key('top-help'), label: tr('guide.help.open'), onTap: () => context.push('/guide'), child: Icon(Icons.help_outline_rounded, size: 22, color: c.fgMuted)),
                  _Target(
                    itemKey: const Key('top-bell'),
                    label: unread > 0 ? tr('shell.inbox_unread', <String, Object?>{'count': unread}) : tr('notif.title'),
                    onTap: () => context.push('/notifications'),
                    child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: <Widget>[
                      Icon(Icons.notifications_none_rounded, size: 24, color: c.fgMuted),
                      if (unread > 0) PositionedDirectional(top: -4, end: -6, child: CountBadge(count: unread, cap: 9)),
                    ]),
                  ),
                  const _NewButton(),
                  _Target(
                    itemKey: const Key('top-avatar'),
                    label: tr('shell.avatar.open', <String, Object?>{'name': me?.name ?? ''}),
                    onTap: () => context.push('/account'),
                    child: ZkAvatar(name: me?.name ?? '', url: me?.avatarUrl, size: 32),
                  ),
                ],
              ),
              ...<Widget>[
                const SizedBox(height: TopBarLook.pad),
                Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: _SearchLine(onTap: () => openPalette(context, ref))),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A 44 target with a word for the reader: a tap, nothing drawn around it.
class _Target extends StatelessWidget {
  const _Target({required this.itemKey, required this.label, required this.onTap, required this.child});
  final Key itemKey;
  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: InkResponse(
          key: itemKey,
          onTap: onTap,
          radius: TopBarLook.target / 2,
          child: SizedBox(width: TopBarLook.target, height: TopBarLook.target, child: Center(child: child)),
        ),
      );
}

/// The dark theme the person last used, so «ليل» brings back the same one (the site's `pref.dark`: «ليل» until they pick another).
final lastDarkThemeProvider = NotifierProvider<LastDarkTheme, String>(LastDarkTheme.new);

class LastDarkTheme extends Notifier<String> {
  @override
  String build() => 'night';

  void remember(String key) => state = key;
}

/// The theme a press of «ليل / نهار» goes to (the site's `useThemeToggle`): the Telegram pair keeps to itself («تيليجرام نهاري» ↔ «تيليجرام ليلي»), a
/// dark theme goes to «نهار», and «ليل» brings back the dark theme the person last used. Pure.
String themeToggleTarget(String current, String lastDark) {
  if (themeOf(current).dark) return current == 'tg-night' ? 'tg-day' : 'day';
  return current == 'tg-day' ? 'tg-night' : lastDark;
}

/// «ليل / نهار»: one switch (the site's `PlainSwitch`) — a knob with a moon at the end of the line when dark, a sun at the start when light. A press saves
/// the other theme for the person (`POST /api/me/theme`), as the account screen does, and the phone follows at once.
class _ThemeSwitch extends ConsumerWidget {
  const _ThemeSwitch();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final dark = ref.zkTheme.dark;
    Future<void> toggle() async {
      // everything the answer needs is taken before the wait: the bar may step away (the keyboard) and be gone when it comes
      final now = ref.read(themeKeyProvider);
      final target = themeToggleTarget(now, ref.read(lastDarkThemeProvider));
      if (themeOf(now).dark) ref.read(lastDarkThemeProvider.notifier).remember(now);
      final repo = ref.read(accountRepositoryProvider);
      final session = ref.read(sessionProvider.notifier);
      final messenger = ScaffoldMessenger.of(context);
      final r = await repo.setTheme(target);
      switch (r) {
        case Ok<void>():
          session.rememberTheme(target);
        case Err<void>(:final failure):
          if (failure.signedOut) {
            unawaited(session.expired(failure));
          } else {
            toastTo(messenger, failure.message);
          }
      }
    }

    return Semantics(
      key: const Key('top-theme'),
      container: true,
      toggled: dark,
      label: tr('shell.theme.aria'),
      value: dark ? tr('shell.theme.night') : tr('shell.theme.day'),
      excludeSemantics: true,
      onTap: toggle,
      child: InkResponse(
        onTap: toggle,
        radius: 28,
        child: SizedBox(
          width: 60,
          height: TopBarLook.target,
          child: Center(
            child: Container(
              width: 52,
              height: 28,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.border)),
              child: AnimatedAlign(
                duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 160),
                alignment: dark ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
                  child: Icon(dark ? Icons.nightlight_round : Icons.wb_sunny_rounded, size: 14, color: c.accentFg),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The gold «جديد» (`bg-accent-2 text-scrim`, a 44 square of 12): a sheet of what a person starts from here.
class _NewButton extends ConsumerWidget {
  const _NewButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Semantics(
      button: true,
      label: tr('shell.new'),
      excludeSemantics: true,
      onTap: () => unawaited(_pick(context, ref)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Material(
          key: const Key('top-new'),
          color: c.accent2,
          borderRadius: BorderRadius.circular(TopBarLook.radius),
          child: InkWell(
            borderRadius: BorderRadius.circular(TopBarLook.radius),
            onTap: () => unawaited(_pick(context, ref)),
            child: SizedBox(width: TopBarLook.target, height: TopBarLook.target, child: Icon(Icons.add_rounded, size: 24, color: c.scrim)),
          ),
        ),
      ),
    );
  }

  Future<void> _pick(BuildContext context, WidgetRef ref) async {
    // taken before the first wait: the bar steps away while the keyboard is up (the new-chat sheet has a field), and this button goes with it
    final router = GoRouter.of(context);
    final chats = ref.read(chatListProvider.notifier);
    final quick = todayQuickAdd(ref.read(todayProvider));
    final chosen = await showZkSheet<NewAction>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => NewSheet(withTask: quick != null),
    );
    if (chosen == null || !context.mounted) return;
    switch (chosen) {
      case NewAction.task:
        if (quick != null) await openQuickAdd(context, quick);
      case NewAction.project:
        unawaited(router.push('/projects'));
      case NewAction.file:
        router.go('/files');
      case NewAction.document:
        unawaited(router.push('/documents'));
      case NewAction.message:
        final id = await showNewChatSheet(context);
        if (id != null) {
          unawaited(chats.refresh());
          unawaited(router.push('/chat/$id'));
        }
      case NewAction.watch:
        router.go('/watch');
    }
  }
}

/// What «جديد» offers, in the site's order (`NEW_ACTIONS`, `src/lib/nav/new-actions.ts`) — the ones the app has a place for.
/// ⚠️ Like the site's, this is discoverability only: each form is refused by the server on its own.
enum NewAction {
  task('shell.new.task', Icons.check_circle_outline_rounded),
  project('shell.new.project', Icons.folder_outlined),
  file('shell.new.doc', Icons.upload_file_rounded),
  document('shell.new.document', Icons.description_outlined),
  message('shell.new.message', Icons.chat_bubble_outline_rounded),
  watch('shell.new.watch', Icons.movie_creation_outlined);

  const NewAction(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// «شو بدك تضيف؟»: the actions as tiles, two to a line.
class NewSheet extends ConsumerWidget {
  const NewSheet({super.key, required this.withTask});

  /// «مهمة» only while the day offers the quick add (`todayQuickAdd`).
  final bool withTask;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final actions = <NewAction>[for (final a in NewAction.values) if (a != NewAction.task || withTask) a];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(tr('shell.new.title'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: c.fg)),
            const SizedBox(height: 12),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.6,
              children: <Widget>[
                for (final a in actions)
                  Material(
                    key: Key('new-${a.name}'),
                    color: c.surface2,
                    borderRadius: BorderRadius.circular(TopBarLook.radius),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(TopBarLook.radius),
                      onTap: () => Navigator.of(context).pop(a),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(children: <Widget>[
                          Icon(a.icon, size: 22, color: c.accent),
                          const SizedBox(width: 10),
                          Expanded(child: Text(tr(a.label), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fg))),
                        ]),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// «وين بدك تروح؟»: the search on a line of its own (`h-11`, a hairline, the surface-1 fill, the glass of a field at rest).
class _SearchLine extends ConsumerWidget {
  const _SearchLine({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Semantics(
      button: true,
      label: tr('pal.open'),
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        key: const Key('top-search'),
        color: c.surface1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(TopBarLook.radius), side: BorderSide(color: c.border)),
        child: InkWell(
          borderRadius: BorderRadius.circular(TopBarLook.radius),
          onTap: onTap,
          child: SizedBox(
            height: TopBarLook.search,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(children: <Widget>[
                Icon(Icons.search_rounded, size: 18, color: c.fgMuted),
                const SizedBox(width: 8),
                Expanded(child: Text(tr('pal.open'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: c.fgMuted))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
