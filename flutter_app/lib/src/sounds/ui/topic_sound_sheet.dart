import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../theme/sheets.dart';
import '../../theme/zk_theme.dart';
import '../chime_rules.dart';
import '../sound_prefs.dart';

/// «صوت هالموضوع» — the site's info panel (`info-sound.tsx`): «كل الرسائل» or «الذكر بس» for ONE topic or group, on this phone only (a conversation member has no such field on the
/// server). A topic set to «الذكر بس» sounds only for a message that names the person.
Future<void> showTopicSoundSheet(BuildContext context, String conversationId) => showZkSheet<void>(context: context, builder: (ctx) => _TopicSound(conversationId: conversationId));

class _TopicSound extends ConsumerWidget {
  const _TopicSound({required this.conversationId});
  final String conversationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final mode = ref.watch(soundPrefsProvider).topicMode(conversationId);
    Widget option(TopicSoundMode m, String label, Key key) => ListTile(
          key: key,
          title: Text(label, style: TextStyle(fontSize: 15, color: c.fg)),
          trailing: mode == m ? Icon(Icons.check_rounded, color: c.accent) : Icon(Icons.radio_button_unchecked, color: c.fgMuted),
          onTap: () => ref.read(soundPrefsProvider.notifier).setTopic(conversationId, m),
        );
    return SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
        Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 2), child: Text(tr('chatsound.mode.title'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: c.fg))),
        Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: Text(tr('chatsound.mode.hint'), style: TextStyle(fontSize: 12.5, height: 1.4, color: c.fgMuted))),
        option(TopicSoundMode.all, tr('chatsound.mode.all'), const Key('topic-sound-all')),
        option(TopicSoundMode.mentions, tr('chatsound.mode.mentions'), const Key('topic-sound-mentions')),
      ]),
    );
  }
}
