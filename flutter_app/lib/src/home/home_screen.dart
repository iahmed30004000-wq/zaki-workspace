import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../auth/session.dart';
import '../chat/ui/avatar.dart';
import '../i18n/i18n.dart';
import '../lock/app_lock.dart';
import '../net/models.dart';
import '../notifications/notifications_state.dart';
import '../projects/ui/projects_widgets.dart' show RowChevron;
import '../providers.dart';
import '../theme/glass.dart';
import '../theme/glass_head.dart';
import '../theme/zk_theme.dart';
import '../work/ui/work_widgets.dart' show toastTo;

/// «المزيد»: who the person is, every other place of the app, the lock switch and the sign-out.
///
/// The site's phone menu (`src/components/shell/drawer.tsx`) drawn as a place of the bar (step 7d): the title on the line of the other places' titles, the
/// person on the accent (their picture or initial, their name, their @name and their job) — a tap opens the account — then the places as quiet rows (a
/// grey icon, the name, the count of what is new, «‹»), and at the end the lock and «تسجيل الخروج» in the danger colour, the last thing, as on the
/// site. The list ends above the floating bar.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(sessionProvider).me;
    final lock = ref.watch(appLockProvider);
    final config = ref.watch(appConfigProvider);
    final c = ref.zk;
    final unread = ref.watch(notificationsProvider.select((s) => s.data?.unreadCount ?? 0));
    Widget place(String key, IconData icon, String label, String path, {int count = 0}) => _PlaceRow(key: Key(key), icon: icon, label: label, count: count, onTap: () => context.push(path));
    Widget line() => Divider(height: 1, thickness: 0.5, indent: MoreLook.inset, endIndent: 0, color: c.border);
    return Scaffold(
      backgroundColor: c.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
              child: GlassListHead(
                titleKey: const Key('home-title'),
                title: tr('nav.tab.more'),
                // opened on top of the chat list by its «⋮», «المزيد» has the way back Material's bar drew there; from the bar at the bottom it is a
                // place of its own and has none. Decided as that bar decided it — a page under this one in its own navigator — which draws the page
                // again when it changes; a dialog over it is no page under it (the last look at step 7d)
                backKey: const Key('home-back'),
                onBack: (ModalRoute.of(context)?.impliesAppBarDismissal ?? false) ? () => context.canPop() ? context.pop() : context.go('/') : null,
              ),
            ),
            Expanded(
              child: ListView(
                // the floating bar of the shell stands at the bottom (MediaQuery holds it): the list ends above it
                padding: EdgeInsets.only(top: 4, bottom: 16 + MediaQuery.paddingOf(context).bottom),
                children: <Widget>[
                  _MeCard(me: me, onTap: () => context.push('/account')),
                  if (config.isNext) const _NextNote(),
                  const SizedBox(height: 6),
                  place('home-notifications', Icons.notifications_none_rounded, tr('notif.title'), '/notifications', count: unread),
                  place('home-files', Icons.folder_open_rounded, tr('nav.files'), '/files'),
                  place('home-watch', Icons.live_tv_rounded, tr('watch.title'), '/watch'),
                  place('home-requests', Icons.inbox_rounded, tr('workreq.title'), '/requests'),
                  place('home-approvals', Icons.fact_check_outlined, tr('nav.approvals'), '/approvals'),
                  place('home-tickets', Icons.confirmation_number_outlined, tr('nav.tickets'), '/tickets'),
                  place('home-ideas', Icons.lightbulb_outline_rounded, tr('nav.ideas'), '/ideas'),
                  place('home-calendar', Icons.calendar_month_outlined, tr('nav.calendar'), '/calendar'),
                  place('home-checkins', Icons.event_available_outlined, tr('checkins.title'), '/checkins'),
                  place('home-time', Icons.timer_outlined, tr('tt.today.title'), '/time'),
                  place('home-spaces', Icons.dashboard_outlined, tr('spaces.overview.title'), '/spaces'),
                  place('home-teamdev', Icons.trending_up_rounded, tr('teamdev.title'), '/team-development'),
                  place('home-production', Icons.checklist_rounded, tr('prod.title'), '/production'),
                  place('home-departments', Icons.account_tree_outlined, tr('dept.title'), '/departments'),
                  place('home-analytics', Icons.bar_chart_rounded, tr('analytics.title'), '/analytics'),
                  place('home-people', Icons.groups_outlined, tr('teams.title'), '/people'),
                  place('home-guide', Icons.menu_book_outlined, tr('guide.title'), '/guide'),
                  place('home-crm', Icons.people_outline_rounded, tr('nav.crm'), '/crm'),
                  place('home-documents', Icons.description_outlined, tr('docs.title'), '/documents'),
                  place('home-knowledge', Icons.inventory_2_outlined, tr('knowledge.title'), '/knowledge'),
                  place('home-campaigns', Icons.campaign_outlined, tr('desk.myCampaigns'), '/campaigns'),
                  place('home-projects', Icons.folder_outlined, tr('nav.projects'), '/projects'),
                  place('home-goals', Icons.flag_outlined, tr('nav.goals'), '/goals'),
                  const SizedBox(height: 6),
                  line(),
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(MoreLook.inset, 12, 16, 12),
                    child: Text(tr('appshell.home_soon'), style: TextStyle(fontSize: 12.5, height: 1.4, color: c.fgMuted)),
                  ),
                  line(),
                  SwitchListTile(
                    key: const Key('lock-switch'),
                    contentPadding: const EdgeInsetsDirectional.fromSTEB(20, 4, 12, 4),
                    secondary: Icon(Icons.fingerprint_rounded, size: 22, color: c.fgMuted),
                    title: Text(tr('applock.switch'), style: TextStyle(fontSize: 15.5, color: c.fg)),
                    subtitle: Text(tr('applock.switch_hint'), style: TextStyle(fontSize: 12.5, height: 1.4, color: c.fgMuted)),
                    value: lock.enabled,
                    onChanged: (on) async {
                      final messenger = ScaffoldMessenger.of(context);
                      final ok = await ref.read(appLockProvider.notifier).setEnabled(on, reason: tr('applock.reason'));
                      if (!ok) toastTo(messenger, tr('applock.unavailable'));
                    },
                  ),
                  line(),
                  // «تسجيل الخروج»: the last thing, one tap, in the danger colour (the site's `SignOutButton`)
                  ListTile(
                    key: const Key('sign-out'),
                    contentPadding: const EdgeInsetsDirectional.fromSTEB(20, 0, 12, 0),
                    minTileHeight: MoreLook.row,
                    leading: Icon(Icons.logout_rounded, size: 22, color: c.danger),
                    title: Text(tr('appshell.sign_out'), style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: c.danger)),
                    onTap: () => ref.read(sessionProvider.notifier).signOut(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The measures of «المزيد» (step 7d).
abstract final class MoreLook {
  /// A place's row: the site's menu rows are 48; a finger's 48 plus room.
  static const double row = 52;

  /// Where a row's words start (after its icon), and where the lines between the groups start.
  static const double inset = 58;

  /// The person's card: its corners and its picture.
  static const double cardRadius = 20;
  static const double picture = 48;

  /// The person's @name and job on the accent: the accent's own text colour, a little quieter (the site's `opacity-85`); its contrast on the accent
  /// is measured in every theme (`more_contrast_test.dart`).
  static const double quiet = 0.85;

  /// The job's capsule and the initial's disc on the accent: the accent's text colour, faint — fainter than the site's `/15` and `/20`, so the words
  /// on them keep 4.5:1 in every theme (at the site's, «سماء» drops to 4.4 and 3.9; measured in `more_contrast_test.dart`).
  static const double capsule = 0.1;
}

/// The person on the accent — the site's phone menu head (`drawer-head`): the picture (or the initial on a disc of the accent's text colour), the name,
/// the @name written left to right and the job in a capsule. A tap opens the account; «‹» says so.
class _MeCard extends ConsumerWidget {
  const _MeCard({required this.me, required this.onTap});
  final Me? me;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final person = me;
    final name = person?.name ?? '';
    final handle = (person?.username ?? '').isNotEmpty ? '@${person!.username}' : (person?.email ?? '');
    final job = person?.jobTitle ?? '';
    final picture = person?.avatarUrl ?? '';
    final quiet = c.accentFg.withValues(alpha: MoreLook.quiet);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Material(
        color: c.accent,
        borderRadius: BorderRadius.circular(MoreLook.cardRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('home-account'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 8, 14),
            child: Row(
              children: <Widget>[
                // the picture or the initial says nothing to a screen reader: the name follows; the initial is the size of its disc whatever the
                // letters, as a picture is
                ExcludeSemantics(
                  child: picture.isNotEmpty
                      ? ZkAvatar(name: name, url: picture, size: MoreLook.picture)
                      : Container(
                          key: const Key('home-me-initial'),
                          width: MoreLook.picture,
                          height: MoreLook.picture,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: c.accentFg.withValues(alpha: MoreLook.capsule)),
                          child: Text(initialOf(name), textScaler: TextScaler.noScaling, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.accentFg)),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(name, key: const Key('home-me-name'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 17, height: 1.25, fontWeight: FontWeight.w700, color: c.accentFg)),
                      if (handle.isNotEmpty || job.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          // each takes what it needs: the job goes under the @name when both do not fit on one line, and only one longer than the
                          // whole line is cut
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              if (handle.isNotEmpty)
                                Text(handle, key: const Key('home-me-handle'), textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: quiet)),
                              if (job.isNotEmpty)
                                Container(
                                  key: const Key('home-me-job'),
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(color: c.accentFg.withValues(alpha: MoreLook.capsule), borderRadius: BorderRadius.circular(999)),
                                  child: Text(job, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.accentFg)),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 22, color: c.accentFg),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// «زاكي — تجريبي»: the test build says what it is, quietly, under the person.
class _NextNote extends ConsumerWidget {
  const _NextNote();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Container(
      key: const Key('next-banner'),
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(14)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.science_outlined, size: 18, color: c.fgMuted),
          const SizedBox(width: 8),
          Expanded(child: Text('${tr('appshell.next_label')} · ${tr('appshell.next_banner')}', style: TextStyle(fontSize: 12.5, height: 1.4, color: c.fgMuted))),
        ],
      ),
    );
  }
}

/// One place: a grey icon, its name, the count of what is new there (the accent's badge), and «‹» — the site's menu row, as a list row (D1).
class _PlaceRow extends ConsumerWidget {
  const _PlaceRow({super.key, required this.icon, required this.label, required this.onTap, this.count = 0});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Material(
      color: c.surface,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: MoreLook.row),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 6, 12, 6),
            child: Row(
              children: <Widget>[
                Icon(icon, size: 22, color: c.fgMuted),
                const SizedBox(width: MoreLook.inset - 20 - 22),
                Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15.5, color: c.fg))),
                if (count > 0) ...<Widget>[CountBadge(count: count), const SizedBox(width: 4)],
                const RowChevron(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
