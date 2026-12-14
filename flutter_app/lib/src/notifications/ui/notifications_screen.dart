import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../filters/filter_bar.dart';
import '../../filters/filter_state.dart';
import '../../filters/glass_search.dart';
import '../../filters/list_filter.dart';
import '../../filters/list_specs.dart';
import '../../i18n/dates.dart';
import '../../i18n/i18n.dart';
import '../../projects/ui/projects_widgets.dart';
import '../../theme/glass.dart';
import '../../theme/glass_head.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/work_widgets.dart';
import '../../work/work_text.dart';
import '../notifications_models.dart';
import '../notifications_state.dart';

/// «الإشعارات» (F4): the bell as a list — what is unread is bold with a dot. A tap marks it read and opens what it is about when the phone has that screen (a task, a chat);
/// the menu marks one read or deletes it, and «تحديد الكل كمقروء» clears the bell.
///
/// In glass (step 7d): the chat list's head — the way back, the title, and ONE glass pill with «تحديد الكل كمقروء» (while something is unread), the
/// filter and the search (the search opens as a glass field in the title's place).
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> with GlassListSearch<NotificationsScreen> {
  @override
  String get searchFilterKey => notificationsSpec.key;

  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => ref.read(notificationsProvider.notifier).refresh()));
  }

  NotificationsController get _ctl => ref.read(notificationsProvider.notifier);

  Future<void> _open(NotificationItem n) async {
    unawaited(_ctl.read(n.id));
    final route = appRouteOf(n.linkUrl) ?? (n.taskId != null ? '/task/${n.taskId}' : null);
    if (route != null && mounted) await context.push(route);
  }

  Future<void> _readAll() async {
    final ok = await _ctl.readAll();
    if (!ok && mounted) toast(context, tr('chatc.failed'));
  }

  Future<void> _delete(NotificationItem n) async {
    final failure = await _ctl.delete(n.id);
    if (failure != null && mounted) toastFailure(context, failure);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationsProvider);
    final a = state.data;
    final c = ref.zk;
    final filter = ref.watch(filterProvider(notificationsSpec.key));
    followSearchWords();
    final all = a?.items ?? const <NotificationItem>[];
    final shown = applyFilter(all, filter, notificationsSpec);
    final pad = EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 24);
    return Scaffold(
      backgroundColor: c.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
              child: GlassListHead(
                search: searching ? searchPill(pillKey: const Key('notifications-search-pill'), closeKey: const Key('notifications-search-toggle')) : null,
                backKey: const Key('notifications-back'),
                onBack: () => context.canPop() ? context.pop() : context.go('/me'),
                titleKey: const Key('notifications-title'),
                title: tr('notif.title'),
                pill: <Widget>[
                  if (a != null && a.unreadCount > 0) PillIcon(key: const Key('notifications-read-all'), icon: Icons.done_all_rounded, label: tr('notif.markAll'), onPressed: _readAll),
                  if (all.isNotEmpty && canFilterBeyondText(notificationsSpec)) FilterPillButton<NotificationItem>(spec: notificationsSpec, items: all),
                  if (all.isNotEmpty) PillIcon(key: const Key('notifications-search-toggle'), icon: Icons.search_rounded, label: tr('appshell.filter.search'), onPressed: openSearch),
                ],
              ),
            ),
            if (filter.hidesMore) FilterOnNote(filterKey: notificationsSpec.key),
            if (state.failure != null && state.failure!.offline && a != null) QuietBar(state.failure!.message),
            Expanded(
              child: state.closed
                  ? CenterNote(tr('section.view_denied'))
                  : a == null
                      ? (state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => _ctl.refresh()) : const LoadingNote())
                      : RefreshIndicator(
                          onRefresh: () => _ctl.refresh(),
                          child: all.isEmpty
                              ? ListView(physics: const AlwaysScrollableScrollPhysics(), padding: pad, children: <Widget>[SizedBox(height: 320, child: CenterNote(tr('notif.empty')))])
                              : shown.isEmpty
                                  ? const FilterNoResult(filterKey: 'notifications')
                                  : ListView(
                                      key: const Key('notifications-list'),
                                      physics: const AlwaysScrollableScrollPhysics(),
                                      padding: pad,
                                      children: <Widget>[
                                        for (final n in shown)
                                          ListRow(
                                            key: Key('notification-${n.id}'),
                                            leading: SizedBox(
                                              width: 10,
                                              child: n.unread ? Container(key: Key('unread-${n.id}'), width: 8, height: 8, decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle)) : null,
                                            ),
                                            title: n.title.isNotEmpty ? n.title : (hasWord('notif.type.${n.type}') ? tr('notif.type.${n.type}') : ''),
                                            titleColor: n.unread ? c.fg : c.fgMuted,
                                            strong: n.unread,
                                            sub: <String>[if ((n.body ?? '').isNotEmpty) n.body!, if (n.createdAt != null) fmtListTime(n.createdAt!)].join(' · '),
                                            onTap: () => _open(n),
                                            trailing: PopupMenuButton<String>(
                                              key: Key('notification-menu-${n.id}'),
                                              icon: Icon(Icons.more_vert_rounded, size: 20, color: c.fgMuted),
                                              onSelected: (v) => v == 'read' ? _ctl.read(n.id) : _delete(n),
                                              itemBuilder: (context) => <PopupMenuEntry<String>>[
                                                if (n.unread) PopupMenuItem<String>(key: Key('notification-read-${n.id}'), value: 'read', child: Text(tr('notif.markRead'))),
                                                PopupMenuItem<String>(key: Key('notification-delete-${n.id}'), value: 'delete', child: Text(tr('notif.delete'))),
                                              ],
                                            ),
                                          ),
                                      ],
                                    ),
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
