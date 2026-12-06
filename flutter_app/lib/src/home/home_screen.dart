import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../auth/session.dart';
import '../i18n/i18n.dart';
import '../lock/app_lock.dart';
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
    return Scaffold(
      appBar: AppBar(title: Text(tr('appshell.home_title'))),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: <Widget>[
          if (config.isNext)
            Container(
              key: const Key('next-banner'),
              padding: const EdgeInsets.all(12),
              color: theme.colorScheme.surfaceContainerHigh,
              child: Text('${tr('appshell.next_label')} · ${tr('appshell.next_banner')}'),
            ),
          ListTile(title: Text(me?.name ?? ''), subtitle: Text(me?.jobTitle ?? me?.username ?? me?.email ?? '')),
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
