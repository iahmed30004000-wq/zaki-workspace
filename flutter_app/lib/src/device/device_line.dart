import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../desktop/desktop_shell.dart';
import '../i18n/i18n.dart';
import '../net/api_result.dart';
import '../auth/session.dart';
import '../providers.dart';
import '../work/work_text.dart';
import 'windows_line.dart';

/// NOTIFICATIONS AND THE RING OF A CALL WHILE THE APP IS CLOSED (F0b; the Kotlin app's `StreamService`, ported to
/// `android/app/src/main/kotlin/io/zakiai/workspace/LineService.kt`). The phone is paired to the person once (`POST /api/me/app-devices`, the key comes
/// back once and only the Android side keeps it); a foreground service then keeps `/api/device/stream` open with that key and shows what arrives. A tap
/// on a notification comes back here as a page of the site, which the app's router opens. A test uses a stand-in; off Android nothing happens.
abstract class DeviceLine {
  /// False where there is no live line to run (not Android): nothing is paired and no door is called.
  bool get available;

  Future<({bool paired, String deviceId, String owner})> status();

  /// Starts the line. With a [token] the phone is paired now; without one the existing pairing goes on with the new words and address. False when
  /// there is no pairing to run.
  Future<bool> start({String token = '', String deviceId = '', String owner = '', required String base, required Map<String, String> words});

  /// Forgets the pairing on the phone and stops the line.
  Future<void> stop();

  /// The page of the site a tapped notification asked for before the app was open, once.
  Future<String?> initialPath();

  /// What the incoming-call screen needs from the person (Android 13+: the notifications; Android 14+: opening over the lock screen). Both true where nothing is asked.
  Future<({bool notifications, bool fullScreen})> callPermissions();

  /// Asks for what is missing, through the system's own screens.
  Future<void> requestCallPermissions();

  /// A notification was tapped while the app runs.
  set onOpen(void Function(String path)? f);
  void Function(String path)? get onOpenHandler;
}

/// The words the Android side shows (it writes none of its own): the generated dictionary's.
Map<String, String> lineWords() => <String, String>{
      'status': tr('appshell.line.status'),
      'notes': tr('appshell.line.notes'),
      'calls': tr('appshell.line.calls'),
      'title': tr('appshell.line.title'),
      'answer': tr('appshell.line.answer'),
      'decline': tr('appshell.line.decline'),
      'incoming': tr('appshell.line.incoming'),
      'missed': tr('appshell.line.missed'),
    };

class AndroidDeviceLine implements DeviceLine {
  @override
  bool get available => true;

  AndroidDeviceLine() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'open' && call.arguments is String) _onOpen?.call(call.arguments as String);
      return null;
    });
  }

  static const MethodChannel _channel = MethodChannel('io.zakiai.workspace/line');
  void Function(String path)? _onOpen;

  @override
  set onOpen(void Function(String path)? f) => _onOpen = f;

  @override
  void Function(String path)? get onOpenHandler => _onOpen;

  @override
  Future<({bool paired, String deviceId, String owner})> status() async {
    try {
      final m = await _channel.invokeMapMethod<String, Object?>('status');
      return (paired: m?['paired'] == true, deviceId: (m?['deviceId'] as String?) ?? '', owner: (m?['owner'] as String?) ?? '');
    } catch (_) {
      return (paired: false, deviceId: '', owner: '');
    }
  }

  @override
  Future<bool> start({String token = '', String deviceId = '', String owner = '', required String base, required Map<String, String> words}) async {
    try {
      return await _channel.invokeMethod<bool>('start', <String, Object>{'token': token, 'deviceId': deviceId, 'owner': owner, 'base': base, 'words': words}) ?? false;
    } catch (_) {
      return false; // no service: the app works as it did, only a closed app gets nothing
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _channel.invokeMethod<void>('stop');
    } catch (_) {
      // nothing was running
    }
  }

  @override
  Future<({bool notifications, bool fullScreen})> callPermissions() async {
    try {
      final m = await _channel.invokeMapMethod<String, Object?>('callPermissions');
      return (notifications: m?['notifications'] != false, fullScreen: m?['fullScreen'] != false);
    } catch (_) {
      return (notifications: true, fullScreen: true); // nothing to ask where the host cannot tell
    }
  }

  @override
  Future<void> requestCallPermissions() async {
    try {
      await _channel.invokeMethod<void>('requestCallPermissions');
    } catch (_) {
      // the person can allow it from the phone's settings
    }
  }

  @override
  Future<String?> initialPath() async {
    try {
      return await _channel.invokeMethod<String>('initialPath');
    } catch (_) {
      return null;
    }
  }
}

class _NoLine implements DeviceLine {
  @override
  bool get available => false;

  @override
  set onOpen(void Function(String path)? f) {}
  @override
  void Function(String path)? get onOpenHandler => null;
  @override
  Future<({bool paired, String deviceId, String owner})> status() async => (paired: false, deviceId: '', owner: '');
  @override
  Future<bool> start({String token = '', String deviceId = '', String owner = '', required String base, required Map<String, String> words}) async => false;
  @override
  Future<void> stop() async {}
  @override
  Future<({bool notifications, bool fullScreen})> callPermissions() async => (notifications: true, fullScreen: true);
  @override
  Future<void> requestCallPermissions() async {}
  @override
  Future<String?> initialPath() async => null;
}

final deviceLineProvider = Provider<DeviceLine>((ref) => Platform.isAndroid
    ? AndroidDeviceLine()
    : Platform.isWindows
        ? WindowsDeviceLine(shell: ref.read(desktopShellProvider), baseUrl: ref.read(appConfigProvider).baseUrl)
        : _NoLine());

/// Pairs the phone to the signed-in person and keeps the line running; takes the phone off the person's devices when they sign out.
class DeviceLineController {
  DeviceLineController(this._ref);

  final Ref _ref;

  /// A phone that is not paired yet is paired now; one that is paired goes on. A site that has the app's connection switched off (or any refusal) leaves the
  /// phone unpaired: the app works as it did, and the next opening asks again.
  Future<void> ensure() => _running ??= _ensure().whenComplete(() => _running = null);

  Future<void>? _running;

  Future<void> _ensure() async {
    final line = _ref.read(deviceLineProvider);
    if (!line.available) return;
    final me = _ref.read(sessionProvider).me?.id ?? '';
    // no person yet (the session is not loaded): nothing is paired or reused for «nobody»
    if (me.isEmpty) return;
    final base = _ref.read(appConfigProvider).baseUrl;
    final st = await line.status();
    if (st.paired && st.owner == me) {
      await line.start(base: base, words: lineWords());
      return;
    }
    // a pairing that is not this person's (their session ended without signing out) is forgotten here, never inherited
    if (st.paired) await line.stop();
    final api = _ref.read(workspaceApiProvider);
    final r = await api.sendJson('POST', '/api/me/app-devices', body: <String, String>{'name': Platform.operatingSystem});
    if (r is! Ok<Map<String, dynamic>>) return;
    final token = r.value['token'];
    final id = r.value['id'];
    if (token is! String || token.isEmpty) return;
    final deviceId = id is String ? id : '';
    final stillIn = _ref.read(sessionProvider).gate == Gate.inside;
    final started = stillIn && await line.start(token: token, deviceId: deviceId, owner: me, base: base, words: lineWords());
    // a key that nobody keeps (the person signed out meanwhile, or the service would not start) must not stay on the site's list
    if (!started && deviceId.isNotEmpty) {
      try {
        await api.sendJson('DELETE', '/api/me/app-devices/$deviceId');
      } catch (_) {
        // the person can remove the phone from the site's list
      }
    }
  }

  /// Signing out: the phone leaves the person's devices on the site (best effort, while the session still holds), and the line stops.
  Future<void> unpair() async {
    final line = _ref.read(deviceLineProvider);
    if (!line.available) return;
    var deviceId = '';
    try {
      final st = await line.status();
      if (st.paired) deviceId = st.deviceId;
    } catch (_) {
      // no word on the pairing: the line is still stopped below
    }
    // the phone's push address goes first, under the pairing's own key (the site drops that key with the device just below)
    await line.stop();
    if (deviceId.isEmpty) return;
    try {
      await _ref.read(workspaceApiProvider).sendJson('DELETE', '/api/me/app-devices/$deviceId');
    } catch (_) {
      // the site could not be told: the key is still forgotten here, and the person can remove the phone from the site's list
    }
  }
}

final deviceLineControllerProvider = Provider<DeviceLineController>(DeviceLineController.new);

/// Under the signed-in routes: pairs the phone once the person is in, and opens the page of a tapped notification.
class DeviceLineLayer extends ConsumerStatefulWidget {
  const DeviceLineLayer({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<DeviceLineLayer> createState() => _DeviceLineLayerState();
}

class _DeviceLineLayerState extends ConsumerState<DeviceLineLayer> {
  static const String _askedKey = 'callPermissionsAsked';
  late final DeviceLine _line = ref.read(deviceLineProvider);

  void _open(String path) {
    if (!mounted) return;
    final route = appRouteOf(path);
    if (route != null) unawaited(GoRouter.of(context).push(route));
  }

  @override
  void initState() {
    super.initState();
    _line.onOpen = _open;
    unawaited(() async {
      // the page of the notification that started the app opens first, whatever the pairing does
      try {
        final path = await _line.initialPath();
        if (path != null) _open(path);
      } catch (_) {
        // no page to open
      }
      try {
        await ref.read(deviceLineControllerProvider).ensure();
      } catch (_) {
        // the app works as it did; only a closed app gets nothing
      }
      try {
        await _askCallPermissions();
      } catch (_) {
        // the person can allow it from the phone's settings
      }
    }());
  }

  /// Once per install: what the ring of a call needs is explained in the person's words, then the system asks. A refusal is not asked again.
  Future<void> _askCallPermissions() async {
    if (!mounted || !_line.available) return;
    final kv = ref.read(kvStoreProvider);
    if (await kv.read(_askedKey) != null) return;
    final have = await _line.callPermissions();
    if (have.notifications && have.fullScreen) return;
    if (!mounted) return;
    await kv.write(_askedKey, '1');
    if (!mounted) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('appshell.callperm.title')),
        content: Text(tr('appshell.callperm.body')),
        actions: <Widget>[
          TextButton(key: const Key('callperm-later'), onPressed: () => Navigator.of(context).pop(false), child: Text(tr('appshell.callperm.later'))),
          FilledButton(key: const Key('callperm-ok'), onPressed: () => Navigator.of(context).pop(true), child: Text(tr('appshell.callperm.ok'))),
        ],
      ),
    );
    if (yes == true) await _line.requestCallPermissions();
  }

  @override
  void dispose() {
    // a newer layer may already hold the handler (a remount builds the new one before it disposes the old)
    if (_line.onOpenHandler == _open) _line.onOpen = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
