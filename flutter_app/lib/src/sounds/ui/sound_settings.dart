import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../projects/ui/projects_widgets.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/work_widgets.dart';
import '../chat_sounds.dart';
import '../ring_choice.dart';
import '../sound_prefs.dart';
import '../sounds.g.dart';

/// «الإشعارات والأصوات» — the site's «الإعدادات ← الإشعارات» (`notifications-section.tsx` and `chat-sound-block.tsx`), in the place of «إعداداتي» the phone has: the master switch
/// «أصوات الدردشة جوا التطبيق», then «نغمة الرسائل»: the tones, how loud, and «جرّب الصوت». A tap on a tone chooses it and plays it; the volume plays when the finger lifts.
/// All of it is this phone's own (the site keeps it per browser): nothing is sent anywhere.
class SoundSettingsSection extends ConsumerWidget {
  const SoundSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final prefs = ref.watch(soundPrefsProvider);
    final notifier = ref.read(soundPrefsProvider.notifier);
    final sounds = ref.read(chatSoundsProvider);
    final percent = (prefs.volume * 100).round();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
      SectionHeading(tr('settingsMe.s.notifications')),
      SwitchListTile(
        key: const Key('chat-sounds-switch'),
        value: prefs.enabled,
        contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 0, 12, 0),
        title: Text(tr('settingsMe.n.sounds'), style: TextStyle(fontSize: 15, color: c.fg)),
        subtitle: Text(tr('settingsMe.n.sounds.hint'), style: TextStyle(fontSize: 12.5, height: 1.4, color: c.fgMuted)),
        onChanged: notifier.setEnabled,
      ),
      SectionHeading(tr('settingsMe.cs.title')),
      Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 4), child: Text(tr('settingsMe.cs.hint'), style: TextStyle(fontSize: 12, color: c.fgMuted))),
      Semantics(
        label: tr('settingsMe.cs.tones'),
        child: Column(children: <Widget>[
          for (final t in chatTones)
            ListRow(
              key: Key('chat-tone-${t.id}'),
              title: tr(t.labelKey),
              strong: prefs.tone == t.id,
              trailing: prefs.tone == t.id ? Icon(Icons.check_rounded, color: c.accent) : null,
              onTap: () {
                notifier.setTone(t.id);
                sounds.preview(tone: t.id, volume: prefs.volume);
              },
            ),
        ]),
      ),
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 0),
        child: Row(children: <Widget>[
          Expanded(child: Text(tr('settingsMe.cs.volume'), style: TextStyle(fontSize: 15, color: c.fg))),
          Text(tr('settingsMe.cs.volume.value', <String, Object?>{'percent': percent}), key: const Key('chat-volume-value'), textDirection: TextDirection.ltr, style: TextStyle(fontSize: 13, color: c.fgMuted)),
        ]),
      ),
      Slider(
        key: const Key('chat-volume'),
        value: percent.toDouble(),
        min: 0,
        max: 100,
        divisions: 20,
        onChanged: (v) => notifier.setVolume(v / 100),
        onChangeEnd: (v) => sounds.preview(tone: prefs.tone, volume: v / 100),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton.icon(
            key: const Key('chat-sound-try'),
            icon: const Icon(Icons.volume_up_rounded, size: 18),
            onPressed: () => sounds.preview(tone: prefs.tone, volume: prefs.volume),
            label: Text(tr('settingsMe.cs.try')),
          ),
        ),
      ),
      const RingSettingsSection(),
    ]);
  }
}


/// «نغمة المكالمات الواردة» — the site's block of the same name (`notifications-section.tsx`): «افتراضي» (what this phone always rang), then the site's eight, each with its own
/// «جرّبها» (a few seconds). A tap chooses AND tries it. ⚠️ With the app closed the phone rings its own ringtone; 🔧 the way round is said under the list.
class RingSettingsSection extends ConsumerWidget {
  const RingSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final chosen = ref.watch(soundPrefsProvider).ring;
    final notifier = ref.read(soundPrefsProvider.notifier);
    final preview = ref.read(ringPreviewProvider);
    void pick(String? id) {
      notifier.setRing(id);
      unawaited(preview.play(id));
    }

    Widget row(String? id, String label) => ListRow(
          key: Key('ring-${id ?? 'default'}'),
          title: label,
          strong: chosen == id,
          leading: chosen == id ? Icon(Icons.check_rounded, color: c.accent) : const SizedBox(width: 24),
          trailing: id == null ? null : TextButton(key: Key('ring-try-$id'), onPressed: () => unawaited(preview.play(id)), child: Text(tr('calls.tone.try'))),
          onTap: () => pick(id),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
      SectionHeading(tr('calls.tone.title')),
      Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 4), child: Text(tr('calls.tone.hint_app'), style: TextStyle(fontSize: 12, color: c.fgMuted))),
      row(null, tr('tgsheets.sounds.default')),
      for (final id in ringTones) row(id, tr(ringToneLabelKey[id]!)),
      WarnFixNote(warning: tr('calls.tone.warn_app'), fix: tr('calls.tone.fix_app'), warningKey: const Key('ring-warning'), fixKey: const Key('ring-fix'), margin: const EdgeInsets.fromLTRB(16, 8, 16, 8)),
    ]);
  }
}
