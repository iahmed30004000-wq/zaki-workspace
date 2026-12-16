import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/desktop/layout/info_panel.dart';
import 'package:zaki_workspace/src/desktop/layout/info_state.dart';
import 'package:zaki_workspace/src/desktop/window_controls.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';

import 'golden/desktop_test.dart' show asDesktop;
import 'golden/support/tour.dart';

Future<Tour> openChat(WidgetTester tester, {double width = 1300}) async {
  asDesktop(tester, size: Size(width, 720));
  final t = await openTour(tester, extra: [ownTitleBarProvider.overrideWithValue(true), desktopFrameProvider.overrideWithValue(true)]);
  final inner = t.api.server!;
  t.api.server = (method, path, query, body) async {
    if (path == '/api/chat/conversations/dm1/media' && query['counts'] == '1') {
      return const Ok<Map<String, dynamic>>(<String, dynamic>{
        'counts': <String, dynamic>{'IMAGE': 14, 'VIDEO': 3, 'FILE': 8, 'AUDIO': 6, 'LINK': 21},
        'parts': <String, dynamic>{'GIF': 2, 'MUSIC': 1},
      });
    }
    return inner(method, path, query, body);
  };
  await tester.tap(find.byKey(const ValueKey<String>('dm1')));
  await tester.pumpAndSettle();
  return t;
}

void main() {
  test('the numbers of the media: GIFs are part of the pictures and music part of the sounds, as the site counts them', () {
    final n = MediaCounts.of(<String, dynamic>{
      'counts': <String, dynamic>{'IMAGE': 14, 'VIDEO': 3, 'FILE': 8, 'AUDIO': 6, 'LINK': 21},
      'parts': <String, dynamic>{'GIF': 2, 'MUSIC': 1},
    })!;
    expect((n.photos, n.gifs, n.audio, n.voice, n.videos, n.files, n.links), (12, 2, 1, 5, 3, 8, 21));
    expect(MediaCounts.of(<String, dynamic>{}), isNull);
  });

  testWidgets('the conversation\'s bar in the pane: the arrow, a search and the info button; the button opens the panel, the × closes it', (tester) async {
    await openChat(tester);
    expect(find.byKey(const Key('conv-back')), findsOneWidget);
    expect(find.byKey(const Key('conv-info-toggle')), findsOneWidget);
    expect(find.byKey(const Key('info-panel')), findsNothing);
    await tester.tap(find.byKey(const Key('conv-info-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('info-panel')), findsOneWidget);
    expect(tester.getSize(find.byKey(const Key('info-panel'))).width, infoPanelWidth);
    expect(find.descendant(of: find.byKey(const Key('info-panel')), matching: find.text('سارة')), findsOneWidget);
    expect(find.byKey(const Key('info-status')), findsOneWidget, reason: 'last seen');
    expect(find.descendant(of: find.byKey(const Key('info-photos')), matching: find.text('12 ${tr('desktop.info.photos')}')), findsOneWidget, reason: '«34 photos»: the number first');
    expect(find.descendant(of: find.byKey(const Key('info-links')), matching: find.text('21 ${tr('desktop.info.links')}')), findsOneWidget);
    await tester.tap(find.byKey(const Key('info-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('info-panel')), findsNothing);
  });

  testWidgets('the panel\'s search asks the conversation to search; its mute button opens the presets', (tester) async {
    final t = await openChat(tester);
    await tester.tap(find.byKey(const Key('conv-info-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('info-mute')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('dm-mute-for')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dm-mute-hour')), findsOneWidget);
    await tester.tap(find.byKey(const Key('dm-mute-hour')));
    await tester.pumpAndSettle();
    expect(t.api.calls.where((c) => c.startsWith('PUT /api/chat/conversations/dm1/me')), hasLength(1));
    await tester.tap(find.byKey(const Key('info-search')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('conv-search-close')), findsOneWidget, reason: 'the conversation\'s own search head');
  });

  testWidgets('a window too narrow for the panel and the pane hides it by itself, and shows it again when widened', (tester) async {
    await openChat(tester, width: 1100);
    await tester.tap(find.byKey(const Key('conv-info-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('info-panel')), findsOneWidget, reason: '1100 − rail − pictures-only list − 340 still leaves the pane its 420');
    tester.view.physicalSize = const Size(860, 720);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('info-panel')), findsNothing);
    expect(find.byKey(const Key('conv-info-toggle')), findsOneWidget, reason: 'the button stays; the person\'s choice is kept');
    tester.view.physicalSize = const Size(1200, 720);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('info-panel')), findsOneWidget);
  });
}
