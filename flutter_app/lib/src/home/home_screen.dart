import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../auth/session.dart';
import '../i18n/i18n.dart';
import '../lock/app_lock.dart';
import '../notifications/notifications_state.dart';
import '../providers.dart';

/// Where a signed-in person lands in F0: who they are, the lock switch, sign-out. The chat is F1; nothing here pretends to be more.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(sessionProvider).me;
    final lock = ref.watch(appLockProvider);
    final config = ref.watch(appConfigProvider);
    final theme = Theme.of(context);
    final unread = ref.watch(notificationsProvider.select((s) => s.data?.unreadCount ?? 0));
    return Scaffold(
      appBar: AppBar(title: Text(tr('appshell.home_title'))),
      body: ListView(
        // the floating bar of the shell stands at the bottom (MediaQuery holds it): the list ends above it
        padding: EdgeInsets.only(top: 8, bottom: 8 + MediaQuery.paddingOf(context).bottom),
        children: <Widget>[
          if (config.isNext)
            Container(
              key: const Key('next-banner'),
              padding: const EdgeInsets.all(12),
              color: theme.colorScheme.surfaceContainerHigh,
              child: Text('${tr('appshell.next_label')} · ${tr('appshell.next_banner')}'),
            ),
          ListTile(key: const Key('home-account'), title: Text(me?.name ?? ''), subtitle: Text(me?.jobTitle ?? me?.username ?? me?.email ?? ''), trailing: const Icon(Icons.chevron_left), onTap: () => context.push('/account')),
          const Divider(),
          ListTile(key: const Key('home-notifications'), leading: unread > 0 ? Badge(label: Text('$unread'), child: const Icon(Icons.notifications_outlined)) : const Icon(Icons.notifications_outlined), title: Text(tr('notif.title')), trailing: const Icon(Icons.chevron_left), onTap: () => context.push('/notifications')),
          ListTile(key: const Key('home-files'), leading: const Icon(Icons.folder_open_outlined), title: Text(tr('nav.files')), trailing: const Icon(Icons.chevron_left), onTap: () => context.push('/files')),
          ListTile(key: const Key('home-watch'), leading: const Icon(Icons.live_tv_outlined), title: Text(tr('watch.title')), trailing: const Icon(Icons.chevron_left), onTap: () => context.push('/watch')),
          ListTile(key: const Key('home-requests'), leading: const Icon(Icons.inbox_outlined), title: Text(tr('workreq.title')), trailing: const Icon(Icons.chevron_left), onTap: () => context.push('/requests')),
          ListTile(key: const Key('home-approvals'), leading: const Icon(Icons.fact_check_outlined), title: Text(tr('nav.approvals')), trailing: const Icon(Icons.chevron_left), onTap: () => context.push('/approvals')),
          ListTile(key: const Key('home-tickets'), leading: const Icon(Icons.confirmation_number_outlined), title: Text(tr('nav.tickets')), trailing: const Icon(Icons.chevron_left), onTap: () => context.push('/tickets')),
          ListTile(key: const Key('home-ideas'), leading: const Icon(Icons.lightbulb_outline), title: Text(tr('nav.ideas')), trailing: const Icon(Icons.chevron_left), onTap: () => context.push('/ideas')),
          ListTile(key: const Key('home-calendar'), leading: const Icon(Icons.calendar_month_outlined), title: Text(tr('nav.calendar')), trailing: const Icon(Icons.chevron_left), onTap: () => context.push('/calendar')),
          ListTile(key: const Key('home-checkins'), leading: const Icon(Icons.event_available_outlined), title: Text(tr('checkins.title')), trailing: const Icon(Icons.chevron_left), onTap: () => context.push('/checkins')),
          ListTile(key: const Key('home-time'), leading: const Icon(Icons.timer_outlined), title: Text(tr('tt.today.title')), trailing: const Icon(Icons.chevron_left), onTap: () => context.push('/time')),
          ListTile(key: const Key('home-spaces'), leading: const Icon(Icons.dashboard_outlined), title: Text(tr('spaces.overview.title')), trailing: const Icon(Icons.chevron_left), onTap: () => context.push('/spaces')),
          ListTile(key: const Key('home-teamdev'), leading: const Icon(Icons.trending_up), title: Text(tr('teamdev.title')), trailing: const Icon(Icons.chevron_left), onTap: () => context.push('/team-development')),
          ListTile(key: const Key('home-production'), leading: const Icon(Icons.checklist), title: Text(tr('prod.title')), trailing: const Icon(Icons.chevron_left), onTap: () => context.push('/production')),
          ListTile(key: const Key('home-departments'), leading: const Icon(Icons.account_tree_outlined), title: Text(tr('dept.title')), trailing: const Icon(Icons.chevron_left), onTap: () => context.push('/departments')),
          ListTile(key: const Key('home-analytics'), leading: const Icon(Icons.bar_chart), title: Text(tr('analytics.title')), trailing: const Icon(Icons.chevron_left), onTap: () => context.push('/analytics')),
          ListTile(key: const Key('home-people'), leading: const Icon(Icons.groups_outlined), title: Text(tr('teams.title')), trailing: const Icon(Icons.chevron_left), onTap: () => context.push('/people')),
          ListTile(key: const Key('home-guide'), leading: const Icon(Icons.menu_book_outlined), title: Text(tr('guide.title')), trailing: const Icon(Icons.chevron_left), onTap: () => context.push('/guide')),
          ListTile(key: const Key('home-crm'), leading: const Icon(Icons.people_outline), title: Text(tr('nav.crm')), trailing: const Icon(Icons.chevron_left), onTap: () => context.push('/crm')),
          ListTile(key: const Key('home-documents'), leading: const Icon(Icons.description_outlined), title: Text(tr('docs.title')), trailing: const Icon(Icons.chevron_left), onTap: () => context.push('/documents')),
          ListTile(key: const Key('home-knowledge'), leading: const Icon(Icons.inventory_2_outlined), title: Text(tr('knowledge.title')), trailing: const Icon(Icons.chevron_left), onTap: () => context.push('/knowledge')),
          ListTile(key: const Key('home-campaigns'), leading: const Icon(Icons.campaign_outlined), title: Text(tr('desk.myCampaigns')), trailing: const Icon(Icons.chevron_left), onTap: () => context.push('/campaigns')),
          ListTile(key: const Key('home-projects'), leading: const Icon(Icons.folder_outlined), title: Text(tr('nav.projects')), trailing: const Icon(Icons.chevron_left), onTap: () => context.push('/projects')),
          ListTile(key: const Key('home-goals'), leading: const Icon(Icons.flag_outlined), title: Text(tr('nav.goals')), trailing: const Icon(Icons.chevron_left), onTap: () => context.push('/goals')),
          const Divider(),
          Padding(padding: const EdgeInsets.all(16), child: Text(tr('appshell.home_soon'), style: TextStyle(color: theme.colorScheme.onSurfaceVariant))),
          const Divider(),
          SwitchListTile(
            key: const Key('lock-switch'),
            title: Text(tr('applock.switch')),
            subtitle: Text(tr('applock.switch_hint')),
            value: lock.enabled,
            onChanged: (on) async {
              final messenger = ScaffoldMessenger.of(context);
              final ok = await ref.read(appLockProvider.notifier).setEnabled(on, reason: tr('applock.reason'));
              if (!ok) messenger.showSnackBar(SnackBar(content: Text(tr('applock.unavailable'))));
            },
          ),
          const Divider(),
          ListTile(
            key: const Key('sign-out'),
            title: Text(tr('appshell.sign_out')),
            onTap: () => ref.read(sessionProvider.notifier).signOut(),
          ),
        ],
      ),
    );
  }
}
