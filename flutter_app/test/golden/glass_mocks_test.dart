import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/chat/chat_models.dart';
import 'package:zaki_workspace/src/chat/items.dart';
import 'package:zaki_workspace/src/chat/ui/avatar.dart';
import 'package:zaki_workspace/src/chat/ui/bubble.dart';
import 'package:zaki_workspace/src/chat/ui/chat_row_tile.dart';
import 'package:zaki_workspace/src/chat/ui/wallpaper.dart';
import 'package:zaki_workspace/src/i18n/dates.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/shell/nav_shell.dart';
import 'package:zaki_workspace/src/theme/glass.dart';
import 'package:zaki_workspace/src/theme/palettes.g.dart';
import 'package:zaki_workspace/src/theme/zk_theme.dart';

import '../support/chat_fixtures.dart';
import '../support/fakes.dart';
import 'support/shots.dart';
import 'support/tour.dart';

/// THE GLASS, SHOWN BEFORE IT IS APPLIED (docs/flutter/REVIEW.md, «الشكل الزجاجي»): mock screens made of the real glass pieces
/// (lib/src/theme/glass.dart), the real bubbles, rows and wallpaper, at the phone's size and with its fonts. The words that the app does not have yet
/// (the last-seen line, the folded calls) are written here as they will read; the real screens take them from the generated dictionary.
void main() {
  Future<void> mount(WidgetTester tester, String theme, Widget Function(ZkColors c) screen) async {
    final r = rig();
    final container = ProviderContainer(overrides: r.overrides);
    addTearDown(container.dispose);
    container.read(themeKeyProvider.notifier).follow(theme);
    final t = themeOf(theme);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: materialThemeOf(t),
        builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
        home: screen(t.colors),
      ),
    ));
    await tester.pumpAndSettle();
  }

  for (final theme in ['night', 'tg-day']) {
    screenTest('mock · $theme · conversation', (tester) async {
      await mount(tester, theme, (c) => _ConversationMock(c: c));
      await shot(tester, 'mock/$theme/conversation');
    });
    screenTest('mock · $theme · chat list', (tester) async {
      await mount(tester, theme, (c) => _ChatListMock(c: c));
      await shot(tester, 'mock/$theme/chat_list');
    });
  }

  screenTest('mock · every theme · the glass header and composer', (tester) async {
    asPhone(tester, size: const Size(392, 1180));
    await mount(tester, 'night', (_) => const _EveryTheme());
    await shot(tester, 'mock/every_theme');
  });
}

const double _top = statusBar + 6;
const double _bottom = gestureBar + 8;

List<Message> _messages() => [
      for (final j in dmMessages().where((m) => const {'m03', 'm04', 'm05', 'm06', 'm07', 'm08', 'm09', 'm10'}.contains(m['id']))) Message(j),
    ];

class _ConversationMock extends StatelessWidget {
  const _ConversationMock({required this.c});
  final ZkColors c;

  @override
  Widget build(BuildContext context) {
    final items = buildItems(messages: _messages());
    return Scaffold(
      body: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: WallpaperPainter(base: c.chatWallpaper, pattern: c.chatPattern))),
        Positioned.fill(
          child: ListView(
            reverse: true,
            padding: const EdgeInsets.only(top: _top + 56, bottom: _bottom + 64),
            children: [
              for (final it in items.reversed) ...[
                if (it is MessageItem && it.message.id == 'm03') const _CallsChip(count: 5),
                if (it is MessageItem) MessageBubble(item: it, onLongPress: (_) {}) else if (it is DayItem) CenterPill(text: fmtDayHeading(it.day)),
              ],
            ],
          ),
        ),
        Positioned(top: _top, left: 8, right: 8, child: _Header(c: c)),
        Positioned(bottom: _bottom, left: 8, right: 8, child: _Composer(c: c)),
        Positioned(bottom: _bottom + 46 + 14, left: 12, child: GlassButton(icon: Icons.keyboard_arrow_down_rounded, label: 'jump', color: c.accent, iconSize: 28, badge: 2, onPressed: () {})),
      ]),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.c});
  final ZkColors c;

  @override
  Widget build(BuildContext context) => Row(children: [
        GlassButton(icon: Icons.arrow_back_rounded, label: 'back', onPressed: () {}),
        const SizedBox(width: 6),
        Expanded(
          child: Glass(
            radius: 22,
            padding: const EdgeInsetsDirectional.only(start: 4, end: 12),
            child: SizedBox(
              height: 44,
              child: Row(children: [
                const ZkAvatar(name: 'سارة', size: 36),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('سارة', maxLines: 1, style: TextStyle(fontSize: 15.5, height: 1.2, fontWeight: FontWeight.w600, color: c.fg)),
                    Text('آخر ظهور اليوم 9:41 ص', maxLines: 1, style: TextStyle(fontSize: 12, height: 1.2, color: c.fgMuted)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
        const SizedBox(width: 6),
        GlassPill(content: GlassContent.icons, children: [
          PillIcon(icon: Icons.videocam_rounded, label: 'video', color: c.accent, onPressed: () {}),
          PillIcon(icon: Icons.call_rounded, label: 'call', color: c.accent, onPressed: () {}),
          PillIcon(icon: Icons.search_rounded, label: 'search', onPressed: () {}),
        ]),
      ]);
}

class _Composer extends StatelessWidget {
  const _Composer({required this.c});
  final ZkColors c;

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Glass(
            radius: 23,
            child: SizedBox(
              height: 46,
              child: Row(children: [
                PillIcon(icon: Icons.sentiment_satisfied_alt_rounded, label: 'emoji', color: c.fgMuted, size: 44, iconSize: 24, onPressed: () {}),
                Expanded(child: Text(tr('chatc.message'), style: TextStyle(fontSize: 16, color: c.fgMuted))),
                PillIcon(icon: Icons.attach_file_rounded, label: 'attach', color: c.fgMuted, size: 44, iconSize: 23, onPressed: () {}),
              ]),
            ),
          ),
        ),
        const SizedBox(width: 6),
        GlassButton(icon: Icons.mic_rounded, label: 'mic', size: 46, iconSize: 24, tone: GlassTone.accent, onPressed: () {}),
      ]);
}

/// The site's folded run of call lines: one pill with the phone and the count, a tap opens the list.
class _CallsChip extends ConsumerWidget {
  const _CallsChip({required this.count});
  final int count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Glass(
          radius: 16,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.call_rounded, size: 16, color: c.accent),
            const SizedBox(width: 6),
            Text('$count مكالمات', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.fg)),
            const SizedBox(width: 4),
            Icon(Icons.chevron_left_rounded, size: 18, color: c.fgMuted),
          ]),
        ),
      ),
    );
  }
}

class _ChatListMock extends StatelessWidget {
  const _ChatListMock({required this.c});
  final ZkColors c;

  @override
  Widget build(BuildContext context) {
    final rows = [
      row('t1', kind: 'TOPIC', title: 'إعلانات الشركة', lastBody: 'اجتماع الأحد الساعة 10', at: at(0, 9, 5), pinned: true),
      row('dm1', title: 'سارة', unread: 2, lastBody: 'تمام، بدي جرد الأصناف قبل الساعة 3', at: at(0, 9, 21)),
      row('g2', kind: 'GROUP', title: 'فريق المستودع', unread: 5, mentions: 1, lastBody: 'وصلت الشحنة الثانية', at: at(0, 8, 47)),
      row('dm2', title: 'محمد', lastBody: 'بعتلك الملف', at: at(0, 8, 30), mine: true),
      row('g1', kind: 'GROUP', title: 'المبيعات', lastBody: 'التقرير جاهز', at: at(0, 8, 2), muted: true),
      row('dm3', title: 'ليلى', lastBody: 'شكراً إلك', at: at(0, 7, 40)),
      row('dm4', title: 'خالد', lastBody: 'بكرة بنكمل', at: at(0, 7, 15)),
      row('g3', kind: 'GROUP', title: 'الإدارة', lastBody: 'تمت الموافقة', at: at(0, 6, 58)),
      row('dm5', title: 'رامي', lastBody: 'وصلت', at: at(0, 6, 20)),
    ];
    final folders = ['الكل', 'غير مقروء', 'مجموعات', 'خاص'];
    return Scaffold(
      backgroundColor: c.surface,
      body: Stack(children: [
        Positioned.fill(
          child: ListView(
            padding: const EdgeInsets.only(top: _top + 104, bottom: _bottom + 84),
            children: [for (final j in rows) ChatRowTile(row: ChatRow(j), onTap: () {})],
          ),
        ),
        Positioned(
          top: _top,
          left: 8,
          right: 8,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const SizedBox(width: 8),
              Expanded(child: Text(tr('chath.title'), style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: c.fg))),
              GlassButton(icon: Icons.search_rounded, label: 'search', onPressed: () {}),
            ]),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: GlassPill(padding: const EdgeInsets.all(3), spacing: 2, children: [
                for (var i = 0; i < folders.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: i == 0 ? c.accent.withValues(alpha: 0.15) : null, borderRadius: BorderRadius.circular(19)),
                    child: Row(children: [
                      Text(folders[i], style: TextStyle(fontSize: 14, fontWeight: i == 0 ? FontWeight.w600 : FontWeight.w400, color: i == 0 ? c.accent : c.fgMuted)),
                      if (i == 1) ...[const SizedBox(width: 6), const CountBadge(count: 2)],
                    ]),
                  ),
              ]),
            ),
          ]),
        ),
        Positioned(bottom: _bottom + 76, left: 16, child: GlassButton(icon: Icons.edit_rounded, label: 'new', size: 56, iconSize: 24, tone: GlassTone.accent, onPressed: () {})),
        Positioned(bottom: _bottom, left: 12, right: 12, child: _TabBar(c: c)),
      ]),
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({required this.c});
  final ZkColors c;

  @override
  Widget build(BuildContext context) => Glass(
        radius: 26,
        padding: const EdgeInsets.all(4),
        child: Row(children: [
          for (var i = 0; i < navPlaces.length; i++)
            Expanded(
              child: Container(
                height: 54,
                decoration: BoxDecoration(color: i == 0 ? c.accent.withValues(alpha: 0.15) : null, borderRadius: BorderRadius.circular(22)),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Stack(clipBehavior: Clip.none, children: [
                    Icon(i == 0 ? navPlaces[i].selectedIcon : navPlaces[i].icon, size: 22, color: i == 0 ? c.accent : c.fgMuted),
                    if (i == 0) const PositionedDirectional(top: -6, end: -14, child: CountBadge(count: 3)),
                  ]),
                  const SizedBox(height: 3),
                  Text(tr(navPlaces[i].label), style: TextStyle(fontSize: 12, fontWeight: i == 0 ? FontWeight.w600 : FontWeight.w400, color: i == 0 ? c.accent : c.fgMuted)),
                ]),
              ),
            ),
        ]),
      );
}

/// The header and the composer of the conversation in each of the eight themes, over each theme's own wallpaper.
class _EveryTheme extends ConsumerWidget {
  const _EveryTheme();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        body: Padding(
          padding: const EdgeInsets.only(top: statusBar, bottom: gestureBar),
          child: Column(children: [
            for (final t in zkThemes)
              Expanded(
                child: ProviderScope(
                  overrides: [themeKeyProvider.overrideWith(() => _Fixed(t.key))],
                  child: Theme(
                    data: materialThemeOf(t),
                    child: Stack(children: [
                      Positioned.fill(child: CustomPaint(painter: WallpaperPainter(base: t.colors.chatWallpaper, pattern: t.colors.chatPattern))),
                      Positioned(top: 8, left: 8, right: 8, child: _Header(c: t.colors)),
                      Positioned(bottom: 8, left: 8, right: 8, child: _Composer(c: t.colors)),
                      PositionedDirectional(
                        top: 62,
                        start: 0,
                        end: 0,
                        child: Center(child: Text(t.label, style: TextStyle(fontSize: 11, color: t.colors.fgMuted))),
                      ),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      );
}

class _Fixed extends ThemeKeyController {
  _Fixed(this.key);
  final String key;
  @override
  String build() => key;
}
