import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../i18n/i18n.dart';
import '../theme/zk_theme.dart';
import 'app_updater.dart';

/// «في نسخة جديدة»: on «المزيد», only while a newer version is known. It asks first (the window of `UpdateLayer`), then downloads; the person presses «نزّل وثبّت» here or in the window (the phone's own box asks the
/// last yes). Nothing is drawn when the app is up to date, when the updater has nothing to do on this computer, or before the first look.
class UpdateCard extends ConsumerWidget {
  const UpdateCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(updateProvider);
    final offer = s.offer;
    if (s.phase == UpdatePhase.none || offer == null) return const SizedBox.shrink();
    final c = ref.zk;
    final ctl = ref.read(updateProvider.notifier);
    final pct = (s.progress * 100).round();
    final Widget action = switch (s.phase) {
      UpdatePhase.offered => Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(children: <Widget>[
            Expanded(child: Text(tr('appupdate.offered'), key: const Key('update-hint'), style: TextStyle(fontSize: 13, color: c.fgMuted))),
            FilledButton(key: const Key('update-accept'), onPressed: ctl.accept, child: Text(tr('appupdate.dialog.now'))),
          ]),
        ),
      UpdatePhase.downloading => Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            LinearProgressIndicator(key: const Key('update-progress'), value: s.progress == 0 ? null : s.progress, color: c.accent, backgroundColor: c.border),
            const SizedBox(height: 6),
            Text(tr('appupdate.downloading', <String, Object?>{'pct': pct}), style: TextStyle(fontSize: 12.5, color: c.fgMuted)),
          ]),
        ),
      UpdatePhase.failed => Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(children: <Widget>[
            Expanded(child: Text(tr('appupdate.failed'), key: const Key('update-failed'), style: TextStyle(fontSize: 13, color: c.danger))),
            TextButton(key: const Key('update-retry'), onPressed: ctl.retry, child: Text(tr('appupdate.retry'))),
          ]),
        ),
      _ => Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(children: <Widget>[
            Expanded(
              child: Text(s.phase == UpdatePhase.needsPermission ? tr('appupdate.allow') : tr('appupdate.ready'), key: const Key('update-hint'), style: TextStyle(fontSize: 13, height: 1.4, color: c.fgMuted)),
            ),
            FilledButton(key: const Key('update-install'), onPressed: ctl.install, child: Text(tr('appupdate.install'))),
          ]),
        ),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: DecoratedBox(
        key: const Key('update-card'),
        decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(12), border: Border.all(color: c.accent.withValues(alpha: 0.5), width: 0.8)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Row(children: <Widget>[
              Icon(Icons.system_update_rounded, size: 20, color: c.accent),
              const SizedBox(width: 8),
              Expanded(child: Text(tr('appupdate.title'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.fg))),
              Text(tr('appupdate.version', <String, Object?>{'name': offer.name}), style: TextStyle(fontSize: 12.5, color: c.fgMuted)),
            ]),
            action,
          ]),
        ),
      ),
    );
  }
}
