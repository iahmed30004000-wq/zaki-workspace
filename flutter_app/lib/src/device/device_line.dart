import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../i18n/i18n.dart';
import '../net/api_result.dart';
import '../providers.dart';
import '../work/work_text.dart';

/// NOTIFICATIONS AND THE RING OF A CALL WHILE THE APP IS CLOSED (F0b; the Kotlin app's `StreamService`, ported to
/// `android/app/src/main/kotlin/io/zakiai/workspace/LineService.kt`). The phone is paired to the person once (`POST /api/me/app-devices`, the key comes
/// back once and only the Android side keeps it); a foreground service then keeps `/api/device/stream` open with that key and shows what arrives. A tap
/// on a notification comes back here as a page of the site, which the app's router opens. A test uses a stand-in; off Android nothing happens.
abstract class DeviceLine {
  /// False where there is no live line to run (not Android): nothing is paired and no door is called.
  bool get available;

  Future<({bool paired, String deviceId})> status();

  /// Starts the line. With a [token] the phone is paired now; without one the existing pairing goes on with the new words and address. False when
  /// there is no pairing to run.
  Future<bool> start({String token = '', String deviceId = '', required String base, required Map<String, String> words});

  /// Forgets the pairing on the phone and stops the line.
  Future<void> stop();

  /// The page of the site a tapped notification asked for before the app was open, once.
  Future<String?> initialPath();

  /// A notification was tapped while the app runs.
  set onOpen(void Function(String path)? f);
}

/// The words the Android side shows (it writes none of its own): the generated dictionary's.
Map<String, String> lineWords() => <String, String>{
      'status': tr('appshell.line.status'),
      'notes': tr('appshell.line.notes'),
      'calls': tr('appshell.line.calls'),
      'title': tr('appshell.line.title'),
      'answer': tr('appshell.line.answer'),
      'decline': tr('appshell.line.decline'),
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
  Future<({bool paired, String deviceId})> status() async {
    try {
      final m = await _channel.invokeMapMethod<String, Object?>('status');
      return (paired: m?['paired'] == true, deviceId: (m?['deviceId'] as String?) ?? '');
    } catch (_) {
      return (paired: false, deviceId: '');
    }
  }

  @override
  Future<bool> start({String token = '', String deviceId = '', required String base, required Map<String, String> words}) async {
    try {
      return await _channel.invokeMethod<bool>('start', <String, Object>{'token': token, 'deviceId': deviceId, 'base': base, 'words': words}) ?? false;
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
  Future<({bool paired, String deviceId})> status() async => (paired: false, deviceId: '');
  @override
  Future<bool> start({String token = '', String deviceId = '', required String base, required Map<String, String> words}) async => false;
  @override
  Future<void> stop() async {}
  @override
  Future<String?> initialPath() async => null;
}

final deviceLineProvider = Provider<DeviceLine>((ref) => Platform.isAndroid ? AndroidDeviceLine() : _NoLine());

/// Pairs the phone to the signed-in person and keeps the line running; takes the phone off the person's devices when they sign out.
class DeviceLineController {
  DeviceLineController(this._ref);

  final Ref _ref;

  /// A phone that is not paired yet is paired now; one that is paired goes on. A site that has the app's connection switched off (or any refusal) leaves the
  /// phone unpaired: the app works as it did, and the next opening asks again.
  Future<void> ensure() async {
    final line = _ref.read(deviceLineProvider);
    if (!line.available) return;
    final base = _ref.read(appConfigProvider).baseUrl;
    final st = await line.status();
    if (st.paired) {
      await line.start(base: base, words: lineWords());
      return;
    }
    final r = await _ref.read(workspaceApiProvider).sendJson('POST', '/api/me/app-devices', body: <String, String>{'name': Platform.operatingSystem});
    if (r is! Ok<Map<String, dynamic>>) return;
    final token = r.value['token'];
    final id = r.value['id'];
    if (token is! String || token.isEmpty) return;
    await line.start(token: token, deviceId: id is String ? id : '', base: base, words: lineWords());
  }

  /// Signing out: the phone leaves the person's devices on the site (best effort, while the session still holds), and the line stops.
  Future<void> unpair() async {
    final line = _ref.read(deviceLineProvider);
    if (!line.available) return;
    try {
      final st = await line.status();
      if (st.paired && st.deviceId.isNotEmpty) await _ref.read(workspaceApiProvider).sendJson('DELETE', '/api/me/app-devices/${st.deviceId}');
    } catch (_) {
      // the site could not be told: the key is still forgotten here, and the person can remove the phone from the site's list
    }
    await line.stop();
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
      await ref.read(deviceLineControllerProvider).ensure();
      final path = await _line.initialPath();
      if (path != null) _open(path);
    }());
  }

  @override
  void dispose() {
    _line.onOpen = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
