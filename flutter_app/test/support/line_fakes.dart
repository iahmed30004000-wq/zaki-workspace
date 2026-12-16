import 'package:zaki_workspace/src/device/device_line.dart';

/// The Android live line, scripted: what the app asks of it is recorded.
class FakeDeviceLine implements DeviceLine {
  FakeDeviceLine({this.paired = false, this.deviceId = '', this.owner = '', this.pending, this.startWorks = true, this.notificationsAllowed = true, this.fullScreenAllowed = true});

  bool notificationsAllowed;
  bool fullScreenAllowed;
  int permissionAsks = 0;

  bool paired;
  String deviceId;
  String owner;
  bool startWorks;
  String? pending;
  final List<String> log = <String>[];
  Map<String, String>? lastWords;
  String? lastBase;
  String? lastToken;
  void Function(String path)? opener;

  @override
  bool get available => true;

  @override
  set onOpen(void Function(String path)? f) => opener = f;

  @override
  void Function(String path)? get onOpenHandler => opener;

  @override
  Future<({bool paired, String deviceId, String owner})> status() async => (paired: paired, deviceId: deviceId, owner: owner);

  @override
  Future<bool> start({String token = '', String deviceId = '', String owner = '', required String base, required Map<String, String> words}) async {
    log.add(token.isEmpty ? 'start' : 'pair+start');
    lastToken = token;
    lastBase = base;
    lastWords = words;
    if (!startWorks) return false;
    if (token.isNotEmpty) {
      paired = true;
      this.deviceId = deviceId;
      this.owner = owner;
    }
    return paired;
  }

  @override
  Future<void> stop() async {
    log.add('stop');
    paired = false;
  }

  @override
  Future<({bool notifications, bool fullScreen})> callPermissions() async => (notifications: notificationsAllowed, fullScreen: fullScreenAllowed);

  @override
  Future<void> requestCallPermissions() async {
    permissionAsks++;
    notificationsAllowed = true;
    fullScreenAllowed = true;
  }

  @override
  Future<String?> initialPath() async {
    final p = pending;
    pending = null;
    return p;
  }
}
