import 'package:zaki_workspace/src/device/device_line.dart';

/// The Android live line, scripted: what the app asks of it is recorded.
class FakeDeviceLine implements DeviceLine {
  FakeDeviceLine({this.paired = false, this.deviceId = '', this.pending});

  bool paired;
  String deviceId;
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
  Future<({bool paired, String deviceId})> status() async => (paired: paired, deviceId: deviceId);

  @override
  Future<bool> start({String token = '', String deviceId = '', required String base, required Map<String, String> words}) async {
    log.add(token.isEmpty ? 'start' : 'pair+start');
    lastToken = token;
    lastBase = base;
    lastWords = words;
    if (token.isNotEmpty) {
      paired = true;
      this.deviceId = deviceId;
    }
    return paired;
  }

  @override
  Future<void> stop() async {
    log.add('stop');
    paired = false;
  }

  @override
  Future<String?> initialPath() async {
    final p = pending;
    pending = null;
    return p;
  }
}
