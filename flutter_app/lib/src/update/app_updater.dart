import 'dart:async';
import 'dart:convert';
import 'dart:typed_data' show BytesBuilder;
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../crash/crash_reporter.dart' show appInfoProvider;
import '../providers.dart';
import 'update_models.dart';

/// THE APP UPDATES ITSELF (Ahmad's order of 2026-12-16). It looks for the newest published version, downloads it, checks it (size and SHA-256) and asks the
/// phone to install it: one press, nobody carries an APK by hand. The file is signed with the same key as the app (`Flutter release`), and Android itself
/// refuses to install over the app anything signed by another key. A test uses stand-ins for the network and the installer.
abstract class UpdateSource {
  /// `latest.json` of the release at [feed], decoded; null when it cannot be had.
  Future<Object?> manifest(String feed);

  /// Writes [url] to [to] (a temporary file that is the caller's to keep or delete), telling how many bytes arrived. False when the download did not finish.
  Future<bool> download(Uri url, File to, int maxBytes, void Function(int bytes) onBytes);
}

class HttpUpdateSource implements UpdateSource {
  HttpUpdateSource([HttpClient? client]) : _client = client ?? (HttpClient()..connectionTimeout = const Duration(seconds: 20));
  final HttpClient _client;

  /// A GET that follows redirects by hand: only https, only the hosts GitHub serves releases from, at most [updateMaxRedirects] hops.
  Future<HttpClientResponse?> _get(Uri url) async {
    var at = url;
    for (var hop = 0; hop <= updateMaxRedirects; hop++) {
      if (!updateHostAllowed(at)) return null;
      final req = await _client.getUrl(at);
      req.followRedirects = false;
      final res = await req.close().timeout(const Duration(seconds: 30));
      if (res.isRedirect) {
        final next = redirectTarget(at, res.headers.value(HttpHeaders.locationHeader));
        await res.drain<void>();
        if (next == null) return null;
        at = next;
        continue;
      }
      if (res.statusCode != 200) {
        await res.drain<void>();
        return null;
      }
      return res;
    }
    return null;
  }

  @override
  Future<Object?> manifest(String feed) async {
    try {
      final res = await _get(Uri.parse('$feed/latest.json'));
      if (res == null) return null;
      // a manifest is a few hundred bytes: anything big is not one
      final bytes = BytesBuilder();
      await for (final chunk in res.timeout(const Duration(seconds: 30))) {
        bytes.add(chunk);
        if (bytes.length > 64 * 1024) return null;
      }
      return jsonDecode(utf8.decode(bytes.takeBytes()));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> download(Uri url, File to, int maxBytes, void Function(int bytes) onBytes) async {
    IOSink? sink;
    try {
      final res = await _get(url);
      if (res == null) return false;
      if (res.contentLength > maxBytes) {
        await res.drain<void>();
        return false;
      }
      await to.parent.create(recursive: true);
      sink = to.openWrite();
      var got = 0;
      // a stalled connection ends the download (every chunk has 30 seconds), and so does a download that goes on past 15 minutes
      final stream = res.timeout(const Duration(seconds: 30));
      final work = () async {
        await for (final chunk in stream) {
          sink!.add(chunk);
          got += chunk.length;
          onBytes(got);
          if (got > maxBytes) return false;
        }
        return true;
      }();
      if (!await work.timeout(updateDownloadBudget)) return false;
      await sink.flush();
      await sink.close();
      sink = null;
      return true;
    } catch (_) {
      return false;
    } finally {
      try {
        await sink?.close();
      } catch (_) {}
    }
  }
}

final updateSourceProvider = Provider<UpdateSource>((ref) => HttpUpdateSource());

/// Hands a checked file to the phone's installer. `started`: the system's install box is on screen. `noPermission`: this app may not install yet (the
/// phone's own settings page for it was opened). `noFile`: the file is not one this app downloaded.
enum InstallStart { started, noPermission, noFile }

abstract class ApkInstaller {
  /// False where an app cannot install itself (not Android, and not Windows with a signing certificate): the updater does nothing there.
  bool get available;

  /// What is downloaded: `apk` on the phone, `exe` (the signed installer) on Windows.
  String get fileKind;
  Future<InstallStart> install(String path);
  Future<void> openPermissionSettings();
}

class AndroidApkInstaller implements ApkInstaller {
  static const MethodChannel _channel = MethodChannel('io.zakiai.workspace/update');

  @override
  bool get available => true;

  @override
  String get fileKind => 'apk';

  @override
  Future<InstallStart> install(String path) async {
    try {
      return switch (await _channel.invokeMethod<String>('install', <String, String>{'path': path})) {
        'started' => InstallStart.started,
        'no_permission' => InstallStart.noPermission,
        _ => InstallStart.noFile,
      };
    } catch (_) {
      return InstallStart.noFile;
    }
  }

  @override
  Future<void> openPermissionSettings() async {
    try {
      await _channel.invokeMethod<void>('openSettings');
    } catch (_) {}
  }
}

/// THE WINDOWS PROGRAM UPDATES ITSELF (Ahmad's order of 2026-12-16). Windows has no lock like Android's that refuses a file signed by another key, so the program
/// makes its own: the installer is run only when its SHA-256 and size match the manifest AND Windows reads its signature as made by exactly the certificate
/// whose thumbprint was written into this build (`AppConfig.windowsSigner`, from the certificate the release workflow signs with). A build with no thumbprint
/// never updates itself. The installer runs silently and closes the program (`/CLOSEAPPLICATIONS`, and its own `[Code]` ends a hidden one); the update opens it again.
class WindowsInstaller implements ApkInstaller {
  WindowsInstaller({required this.thumbprint, Future<ProcessResult> Function(String exe, List<String> args)? run, Future<void> Function(String exe, List<String> args)? launch, void Function(int code)? quit})
      : _run = run ?? ((exe, args) => Process.run(exe, args)),
        _launch = launch ?? ((exe, args) async => Process.start(exe, args, mode: ProcessStartMode.detached).then((_) {})),
        _quit = quit ?? exit;

  final String thumbprint;
  final Future<ProcessResult> Function(String exe, List<String> args) _run;
  final Future<void> Function(String exe, List<String> args) _launch;
  final void Function(int code) _quit;

  static final RegExp _thumb = RegExp(r'^[0-9A-Fa-f]{40,64}$');

  @override
  bool get available => _thumb.hasMatch(thumbprint);

  @override
  String get fileKind => 'exe';

  /// True only for a file Windows reads as signed (and not changed since) by the pinned certificate. A certificate the person's own Windows does not trust
  /// (the owner's own, not a bought one) reads as «not trusted»: that is accepted, because the thumbprint is what is pinned; a changed file or no signature is not.
  Future<bool> signedByPinned(String path) async {
    if (!available || path.contains("'") || path.contains('"')) return false;
    final script = "\$s = Get-AuthenticodeSignature -LiteralPath '$path'; "
        "if (\$s.SignerCertificate -ne \$null -and \$s.SignerCertificate.Thumbprint -eq '${thumbprint.toUpperCase()}' -and (\$s.Status -eq 'Valid' -or \$s.Status -eq 'UnknownError' -or \$s.Status -eq 'NotTrusted')) { exit 0 } else { exit 1 }";
    try {
      final r = await _run('powershell.exe', <String>['-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-Command', script]).timeout(const Duration(seconds: 60));
      return r.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<InstallStart> install(String path) async {
    if (!await signedByPinned(path)) return InstallStart.noFile;
    try {
      await _launch(path, const <String>['/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/CLOSEAPPLICATIONS']);
    } catch (_) {
      return InstallStart.noFile;
    }
    // the installer ends this program itself; leaving first keeps its files free
    _quit(0);
    return InstallStart.started;
  }

  @override
  Future<void> openPermissionSettings() async {}
}

class _NoInstaller implements ApkInstaller {
  @override
  bool get available => false;
  @override
  String get fileKind => 'apk';
  @override
  Future<InstallStart> install(String path) async => InstallStart.noFile;
  @override
  Future<void> openPermissionSettings() async {}
}

final apkInstallerProvider = Provider<ApkInstaller>((ref) => Platform.isAndroid
    ? AndroidApkInstaller()
    : Platform.isWindows
        ? WindowsInstaller(thumbprint: AppConfig.windowsSigner)
        : _NoInstaller());

/// Where downloaded updates are kept: a folder of the app's cache (the Android side may hand only this folder to the installer). Replaced at start.
final updateDirProvider = Provider<Directory>((ref) => Directory('${Directory.systemTemp.path}/zaki-updates'));

enum UpdatePhase { none, downloading, ready, needsPermission, failed }

class UpdateState {
  const UpdateState({this.phase = UpdatePhase.none, this.offer, this.progress = 0, this.path});
  final UpdatePhase phase;
  final UpdateOffer? offer;

  /// 0..1 while downloading.
  final double progress;
  final String? path;

  UpdateState copyWith({UpdatePhase? phase, UpdateOffer? offer, double? progress, String? path}) =>
      UpdateState(phase: phase ?? this.phase, offer: offer ?? this.offer, progress: progress ?? this.progress, path: path ?? this.path);
}

/// How long after a look the next one waits (the app asks when it opens and when it comes back, not every minute).
const Duration updateLookEvery = Duration(hours: 6);
const String _lookedKey = 'update.looked';

class UpdateController extends Notifier<UpdateState> {
  bool _busy = false;

  @override
  UpdateState build() => const UpdateState();

  /// Looks for a newer version (at most once in [updateLookEvery] unless [force]) and, when there is one, downloads and checks it.
  Future<void> check({bool force = false}) async {
    final installer = ref.read(apkInstallerProvider);
    if (!installer.available || _busy || state.phase == UpdatePhase.downloading || state.phase == UpdatePhase.ready) return;
    _busy = true;
    try {
      final kv = ref.read(kvStoreProvider);
      final now = DateTime.now().millisecondsSinceEpoch;
      final last = await kv.read(_lookedKey);
      if (!force && last is int && now - last < updateLookEvery.inMilliseconds && now >= last) return;
      final config = ref.read(appConfigProvider);
      final offer = offerOf(await ref.read(updateSourceProvider).manifest(AppConfig.updateFeed), flavor: config.flavor.name, feed: AppConfig.updateFeed, windows: installer.fileKind == 'exe');
      if (offer == null) return; // unreachable or not understood: the next look tries again (not remembered as a look)
      await kv.write(_lookedKey, now);
      if (offer.build <= ref.read(appInfoProvider).versionCode) {
        state = const UpdateState();
        await _clean(keep: null);
        return;
      }
      await _fetch(offer);
    } finally {
      _busy = false;
    }
  }

  File _fileOf(UpdateOffer o) => File('${ref.read(updateDirProvider).path}/zaki-${o.build}.${ref.read(apkInstallerProvider).fileKind}');

  Future<void> _clean({required UpdateOffer? keep}) async {
    try {
      final dir = ref.read(updateDirProvider);
      if (!await dir.exists()) return;
      await for (final e in dir.list()) {
        if (e is File && (keep == null || e.path != _fileOf(keep).path)) await e.delete();
      }
    } catch (_) {}
  }

  Future<void> _fetch(UpdateOffer offer) async {
    final file = _fileOf(offer);
    // one already downloaded and checked for this build is kept
    if (await _checked(file, offer)) {
      state = UpdateState(phase: UpdatePhase.ready, offer: offer, progress: 1, path: file.path);
      return;
    }
    await _clean(keep: null);
    state = UpdateState(phase: UpdatePhase.downloading, offer: offer);
    final part = File('${file.path}.part');
    final done = await ref.read(updateSourceProvider).download(offer.url, part, offer.size, (b) {
      if (ref.mounted) state = state.copyWith(progress: (b / offer.size).clamp(0, 1).toDouble());
    });
    if (!ref.mounted) return;
    if (!done || !await _checked(part, offer)) {
      try {
        await part.delete();
      } catch (_) {}
      state = UpdateState(phase: UpdatePhase.failed, offer: offer);
      return;
    }
    await part.rename(file.path);
    state = UpdateState(phase: UpdatePhase.ready, offer: offer, progress: 1, path: file.path);
  }

  /// The size and the SHA-256 the manifest named: nothing that does not match is ever handed to the installer.
  Future<bool> _checked(File f, UpdateOffer o) async {
    try {
      if (!await f.exists() || await f.length() != o.size) return false;
      return (await sha256.bind(f.openRead()).first).toString() == o.sha256;
    } catch (_) {
      return false;
    }
  }

  /// The person pressed «ثبّت».
  Future<void> install() async {
    final path = state.path;
    final offer = state.offer;
    if ((state.phase != UpdatePhase.ready && state.phase != UpdatePhase.needsPermission) || path == null || offer == null) return;
    // checked again just before it goes to the installer
    if (!await _checked(File(path), offer)) {
      state = UpdateState(phase: UpdatePhase.failed, offer: offer);
      return;
    }
    final installer = ref.read(apkInstallerProvider);
    switch (await installer.install(path)) {
      case InstallStart.started:
        state = state.copyWith(phase: UpdatePhase.ready);
      case InstallStart.noPermission:
        state = state.copyWith(phase: UpdatePhase.needsPermission);
        await installer.openPermissionSettings();
      case InstallStart.noFile:
        state = UpdateState(phase: UpdatePhase.failed, offer: offer);
    }
  }

  /// «جرّب»: a failed download starts again.
  Future<void> retry() async {
    final offer = state.offer;
    if (offer == null || _busy) return;
    _busy = true;
    try {
      await _fetch(offer);
    } finally {
      _busy = false;
    }
  }
}

final updateProvider = NotifierProvider<UpdateController, UpdateState>(UpdateController.new);

/// Under the signed-in routes: looks for an update when the app opens and when it comes back to the front.
class UpdateLayer extends ConsumerStatefulWidget {
  const UpdateLayer({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<UpdateLayer> createState() => _UpdateLayerState();
}

class _UpdateLayerState extends ConsumerState<UpdateLayer> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(Future<void>.microtask(() => ref.read(updateProvider.notifier).check()));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(ref.read(updateProvider.notifier).check());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
