import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../crash/crash_reporter.dart' show appInfoProvider;
import '../i18n/i18n.dart';
import '../theme/zk_theme.dart';
import 'app_updater.dart';

/// «عن التطبيق» (Ahmad's order of 2026-12-16): the installed version, and «شيّك على تحديث» — it reads the published version (`latest.json`) and says the person has the
/// newest, or starts downloading the new one in the same update card (`UpdateCard`, right under it), where one press installs. On «المزيد» and on «حسابي»; in the
/// Windows program also from the icon by the clock. Where the app cannot update itself (a build with nothing to install with) it says the version and that
/// updates are not automatic here.
class AboutAppCard extends ConsumerWidget {
  const AboutAppCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final info = ref.watch(appInfoProvider);
    final s = ref.watch(updateProvider);
    final can = ref.watch(apkInstallerProvider).available;
    final checking = s.look == UpdateLook.checking;
    final String? line = switch (s.look) {
      UpdateLook.checking => tr('appshell.about.checking'),
      UpdateLook.upToDate => tr('appshell.about.up_to_date'),
      UpdateLook.unreachable => tr('appshell.about.unreachable'),
      UpdateLook.none => s.offer != null && s.phase != UpdatePhase.none ? tr('appshell.about.found', <String, Object?>{'name': s.offer!.name}) : null,
    };
    return Padding(
      key: const Key('about-app'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        Row(children: <Widget>[
          Icon(Icons.info_outline_rounded, size: 20, color: c.fgMuted),
          const SizedBox(width: 10),
          Expanded(child: Text(tr('appshell.about.title'), style: TextStyle(fontSize: 15.5, color: c.fg))),
          Text(tr('appshell.about.version', <String, Object?>{'version': info.version, 'build': info.versionCode}), key: const Key('about-version'), textDirection: TextDirection.ltr, style: TextStyle(fontSize: 13, color: c.fgMuted)),
        ]),
        const SizedBox(height: 8),
        if (can)
          Row(children: <Widget>[
            OutlinedButton.icon(
              key: const Key('about-check'),
              icon: const Icon(Icons.system_update_alt_rounded, size: 18),
              onPressed: checking ? null : () => ref.read(updateProvider.notifier).check(force: true),
              label: Text(tr('appshell.about.check')),
            ),
            if (line != null) ...<Widget>[
              const SizedBox(width: 12),
              Expanded(child: Text(line, key: const Key('about-line'), style: TextStyle(fontSize: 13, height: 1.4, color: s.look == UpdateLook.unreachable ? c.danger : c.fgMuted))),
            ],
          ])
        else
          Text(tr('appshell.about.manual'), key: const Key('about-manual'), style: TextStyle(fontSize: 12.5, height: 1.4, color: c.fgMuted)),
      ]),
    );
  }
}
