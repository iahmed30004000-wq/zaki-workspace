import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/calls/call_engine.dart';
import 'package:zaki_workspace/src/calls/call_media.dart';
import 'package:zaki_workspace/src/net/models.dart';
import 'package:zaki_workspace/src/shell/router.dart';
import 'package:zaki_workspace/src/theme/glass.dart';

import 'call_fakes.dart';
import 'chat_fixtures.dart';
import 'fakes.dart';

/// THE APP WITH ITS CALLS, for the call screen's and the ring's tests: signed in on a phone (392×850, the status and gesture bars), a private chat with
/// سارة and a group, the site's call doors and the room scripted.
class CallApp {
  CallApp(this.calls, this.chat, this.r, this.c);
  final FakeCallServer calls;
  final FakeChatServer chat;
  final Rig r;
  final ProviderContainer c;

  FakeRooms get rooms => r.rooms;
  CallUi get ui => c.read(callEngineProvider);

  Future<void> push(WidgetTester tester, String path) async {
    unawaited(c.read(routerProvider).push(path));
    await tester.pumpAndSettle();
  }

  /// The room says somebody came, left, spoke or opened a camera.
  Future<void> changed(WidgetTester tester, List<MediaPeer> others) async {
    rooms.last.others = others;
    rooms.last.emit(const MediaChanged());
    await tester.pumpAndSettle();
  }
}

/// The whole app on a phone, signed in, with a private chat and a group; the site's call doors and the room scripted.
Future<CallApp> boot(WidgetTester tester, {String theme = 'night', void Function(FakeCallServer s, FakeRooms rooms)? setUp, List<Override> extra = const <Override>[]}) async {
  final api = FakeApi(signedIn: true);
  api.meNow = Me(id: 'u1', name: 'أحمد', username: 'ahmad', theme: theme);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة'), row('g1', kind: 'GROUP', title: 'فريق المبيعات')];
  chat.messages['dm1'] = <Map<String, dynamic>>[msg('m1', body: 'صباح الخير')];
  chat.messages['g1'] = <Map<String, dynamic>>[msg('g-m1', body: 'تمام')];
  chat.header('dm1');
  chat.header('g1', kind: 'GROUP', title: 'فريق المبيعات');
  final calls = FakeCallServer()..attach(api);
  final r = rig(api: api);
  setUp?.call(calls, r.rooms);
  tester.view.physicalSize = const Size(392 * 2, 850 * 2);
  tester.view.devicePixelRatio = 2;
  tester.view.padding = const FakeViewPadding(top: 28 * 2, bottom: 16 * 2);
  tester.view.viewPadding = const FakeViewPadding(top: 28 * 2, bottom: 16 * 2);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: <Override>[...r.overrides, ...extra], child: const ZakiApp()));
  await tester.pumpAndSettle();
  return CallApp(calls, chat, r, ProviderScope.containerOf(tester.element(find.byType(ZakiApp))));
}

MediaPeer other(String id, String name, {bool micOn = true, bool speaking = false, Object? video}) => MediaPeer(id: id, name: name, isMe: false, micOn: micOn, speaking: speaking, video: video);

GlassButton button(WidgetTester tester, String key) => tester.widget<GlassButton>(find.byKey(Key(key)));
