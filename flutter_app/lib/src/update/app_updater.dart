import 'dart:async';
import 'dart:convert';
import 'dart:typed_data' show BytesBuilder;
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_router/go_router.dart';

import 'package:material_ui/material_ui.dart' show AlertDialog, FilledButton, TextButton, showDialog;

import '../config/app_config.dart';
import '../desktop/desktop_shell.dart';
import '../crash/crash_reporter.dart' show appInfoProvider;
import '../i18n/i18n.dart';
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
  Future<InstallStart> install(String path, {int build = 0});
  Future<void> openPermissionSettings();
}

class AndroidApkInstaller implements ApkInstaller {
  static const MethodChannel _channel = MethodChannel('io.zakiai.workspace/update');

  @override
  bool get available => true;

  @override
  String get fileKind => 'apk';

  @override
  Future<InstallStart> install(String path, {int build = 0}) async {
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
/// makes its own: the installer is run only when Windows reads its signature as made by exactly the certificate whose thumbprint was written into this build
/// (`AppConfig.windowsSigner`, from the certificate the release workflow signs with) and unchanged since, AND the build number stamped inside the signed file is the
/// one the manifest offered (so an old, validly signed installer cannot be passed off as a new one). A build with no thumbprint never updates itself.
/// The path and the pinned values reach PowerShell through the environment, never inside its script text. The installer runs silently and closes the program
/// (`/CLOSEAPPLICATIONS`, and its own `[Code]` ends a hidden one); the update opens it again.
class WindowsInstaller implements ApkInstaller {
  WindowsInstaller({
    required this.thumbprint,
    Future<int> Function(String exe, List<String> args, Map<String, String> env)? run,
    Future<void> Function(String exe, List<String> args)? launch,
    void Function(int code)? quit,
    Future<String> Function(File f)? stage,
  })  : _run = run ?? _runKilling,
        _launch = launch ?? ((exe, args) async => Process.start(exe, args, mode: ProcessStartMode.detached).then((_) {})),
        _quit = quit ?? exit,
        _stage = stage ?? _copyAside;

  final String thumbprint;
  final Future<int> Function(String exe, List<String> args, Map<String, String> env) _run;
  final Future<void> Function(String exe, List<String> args) _launch;
  final void Function(int code) _quit;
  final Future<String> Function(File f) _stage;

  static final RegExp _thumb = RegExp(r'^[0-9A-Fa-f]{40,64}$');

  /// The check, fixed text: «Valid» (a certificate Windows trusts) or «NotTrusted» (the owner's own certificate, which this Windows does not list) and nothing
  /// else: a changed file, no signature, or any other failure of the signature is refused; the signer must be the pinned one; the stamped build must be the offered one.
  static const String script = r"$p = $env:ZAKI_UPDATE_FILE; "
      r"$s = Get-AuthenticodeSignature -LiteralPath $p; "
      r"if ($s.SignerCertificate -eq $null) { exit 1 }; "
      r"if ($s.SignerCertificate.Thumbprint -ne $env:ZAKI_PINNED) { exit 1 }; "
      r"if ($s.Status -ne 'Valid' -and $s.Status -ne 'NotTrusted') { exit 1 }; "
      r"$parts = (Get-Item -LiteralPath $p).VersionInfo.FileVersion.Split('.'); "
      r"if ($parts.Length -lt 4 -or $parts[3] -ne $env:ZAKI_BUILD) { exit 1 }; "
      r"exit 0";

  static Future<int> _runKilling(String exe, List<String> args, Map<String, String> env) async {
    final p = await Process.start(exe, args, environment: env);
    unawaited(p.stdout.drain<void>());
    unawaited(p.stderr.drain<void>());
    return p.exitCode.timeout(const Duration(seconds: 60), onTimeout: () {
      p.kill();
      return 1;
    });
  }

  /// The file is copied into a new folder with a random name and the check and the launch use the copy: nothing that is swapped in the download folder
  /// after the check can be what runs.
  static Future<String> _copyAside(File f) async {
    final dir = await Directory.systemTemp.createTemp('zaki-run-');
    final copy = File('${dir.path}${Platform.pathSeparator}zaki-windows-setup.exe');
    await f.copy(copy.path);
    return copy.path;
  }

  static String get _powershell => '${Platform.environment['SystemRoot'] ?? r'C:\Windows'}\\System32\\WindowsPowerShell\\v1.0\\powershell.exe';

  @override
  bool get available => _thumb.hasMatch(thumbprint);

  @override
  String get fileKind => 'exe';

  /// True only for a file signed by the pinned certificate, unchanged, and stamped with [build].
  Future<bool> signedByPinned(String path, int build) async {
    if (!available || build < 1) return false;
    try {
      final code = await _run(
        _powershell,
        const <String>['-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-Command', script],
        <String, String>{...Platform.environment, 'ZAKI_UPDATE_FILE': path, 'ZAKI_PINNED': thumbprint.toUpperCase(), 'ZAKI_BUILD': '$build'},
      );
      return code == 0;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<InstallStart> install(String path, {int build = 0}) async {
    final String staged;
    try {
      staged = await _stage(File(path));
    } catch (_) {
      return InstallStart.noFile;
    }
    if (!await signedByPinned(staged, build)) return InstallStart.noFile;
    try {
      await _launch(staged, const <String>['/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/CLOSEAPPLICATIONS']);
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
  Future<InstallStart> install(String path, {int build = 0}) async => InstallStart.noFile;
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

/// [offered]: a newer version is known and the person has not said yes yet (nothing is downloaded before they do).
enum UpdatePhase { none, offered, downloading, ready, needsPermission, failed }

/// What the person's own «شيّك على تحديث» found: nothing asked yet, being looked at, this is the newest version, the place of updates could not be reached.
enum UpdateLook { none, checking, upToDate, unreachable }

class UpdateState {
  const UpdateState({this.phase = UpdatePhase.none, this.offer, this.progress = 0, this.path, this.look = UpdateLook.none});
  final UpdatePhase phase;

  /// The answer to the person's own look (a look the app makes by itself leaves this alone).
  final UpdateLook look;
  final UpdateOffer? offer;

  /// 0..1 while downloading.
  final double progress;
  final String? path;

  UpdateState copyWith({UpdatePhase? phase, UpdateOffer? offer, double? progress, String? path, UpdateLook? look}) =>
      UpdateState(phase: phase ?? this.phase, offer: offer ?? this.offer, progress: progress ?? this.progress, path: path ?? this.path, look: look ?? this.look);
}

/// How long after a look the next one waits when the app only comes back to the front; opening the app and the hourly look always look.
const Duration updateLookEvery = Duration(hours: 1);
const String _lookedKey = 'update.looked';

class UpdateController extends Notifier<UpdateState> {
  bool _busy = false;

  @override
  UpdateState build() => const UpdateState();

  /// The build the person said «مش هلق» to: it is not asked again until the app is opened again (a new run).
  int? declinedBuild;

  /// Looks for a newer version (at most once in [updateLookEvery] unless [force]) and, when there is one, says so ([UpdatePhase.offered]): nothing is
  /// downloaded before the person says yes (`accept`). [onOpen]: the app was just opened, so the rest between looks does not apply.
  Future<void> check({bool force = false, bool onOpen = false}) async {
    final installer = ref.read(apkInstallerProvider);
    if (!installer.available || _busy || state.phase == UpdatePhase.downloading || state.phase == UpdatePhase.ready || state.phase == UpdatePhase.offered) return;
    _busy = true;
    try {
      // the person's own look says it is looking (and what it found); a look the app makes by itself is silent
      if (force) state = state.copyWith(look: UpdateLook.checking);
      final kv = ref.read(kvStoreProvider);
      final now = DateTime.now().millisecondsSinceEpoch;
      final last = await kv.read(_lookedKey);
      if (!force && !onOpen && last is int && now - last < updateLookEvery.inMilliseconds && now >= last) return;
      final config = ref.read(appConfigProvider);
      final offer = offerOf(await ref.read(updateSourceProvider).manifest(AppConfig.updateFeed), flavor: config.flavor.name, feed: AppConfig.updateFeed, windows: installer.fileKind == 'exe');
      if (offer == null) {
        // unreachable or not understood: the next look tries again (not remembered as a look)
        if (force) state = state.copyWith(look: UpdateLook.unreachable);
        return;
      }
      await kv.write(_lookedKey, now);
      if (offer.build <= ref.read(appInfoProvider).versionCode) {
        state = UpdateState(look: force ? UpdateLook.upToDate : UpdateLook.none);
        await _clean(keep: null);
        return;
      }
      // a file already downloaded and checked for this build is kept: it is ready; otherwise the person is asked
      state = await _checked(_fileOf(offer), offer) ? UpdateState(phase: UpdatePhase.ready, offer: offer, progress: 1, path: _fileOf(offer).path) : UpdateState(phase: UpdatePhase.offered, offer: offer);
    } finally {
      _busy = false;
      // a look that ended without an answer (too soon after the last) is not left «looking»
      if (ref.mounted && state.look == UpdateLook.checking) state = state.copyWith(look: UpdateLook.none);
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
    switch (await installer.install(path, build: offer.build)) {
      case InstallStart.started:
        state = state.copyWith(phase: UpdatePhase.ready);
      case InstallStart.noPermission:
        state = state.copyWith(phase: UpdatePhase.needsPermission);
        await installer.openPermissionSettings();
      case InstallStart.noFile:
        state = UpdateState(phase: UpdatePhase.failed, offer: offer);
    }
  }

  /// «نزّل وثبّت»: downloads and checks the new version, then hands it to the installer (one yes does both).
  Future<void> accept() async {
    if (state.phase == UpdatePhase.offered) await download();
    if (state.phase == UpdatePhase.ready || state.phase == UpdatePhase.needsPermission) await install();
  }

  /// «مش هلق»: not now — the app asks again the next time it is opened (never again in this run).
  void decline() => declinedBuild = state.offer?.build;

  /// Downloads and checks the version that was offered (the card's button, or the yes of the window).
  Future<void> download() async {
    final offer = state.offer;
    if (offer == null || _busy || state.phase == UpdatePhase.downloading) return;
    _busy = true;
    try {
      await _fetch(offer);
    } finally {
      _busy = false;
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
  Timer? _hourly;
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // looks when the app opens (whatever the last look was) and every hour while it runs
    unawaited(Future<void>.microtask(() => ref.read(updateProvider.notifier).check(onOpen: true)));
    _hourly = Timer.periodic(updateLookEvery, (_) => unawaited(ref.read(updateProvider.notifier).check()));
    // the Windows program's icon by the clock has «شيّك على تحديث»: the page that shows the answer opens, and it looks
    _shell = ref.read(desktopShellProvider);
    _shell.onCheckUpdate = () {
      if (!mounted) return;
      GoRouter.of(context).go('/me');
      unawaited(ref.read(updateProvider.notifier).check(force: true));
    };
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(ref.read(updateProvider.notifier).check());
  }

  late final DesktopShell _shell;

  @override
  void dispose() {
    _hourly?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _shell.onCheckUpdate = null;
    super.dispose();
  }

  /// A new version is known and the person has not decided: the window asks, by itself, without their looking for a button.
  Future<void> _ask(UpdateState s) async {
    final offer = s.offer;
    final ctl = ref.read(updateProvider.notifier);
    if (_asking || offer == null || ctl.declinedBuild == offer.build || (s.phase != UpdatePhase.offered && s.phase != UpdatePhase.ready)) return;
    _asking = true;
    try {
      final yes = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          key: const Key('update-dialog'),
          title: Text(tr('appupdate.dialog.title')),
          content: Text(tr('appupdate.dialog.body', <String, Object?>{'name': offer.name})),
          actions: <Widget>[
            TextButton(key: const Key('update-later'), onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('appupdate.dialog.later'))),
            FilledButton(key: const Key('update-now'), onPressed: () => Navigator.of(ctx).pop(true), child: Text(tr('appupdate.dialog.now'))),
          ],
        ),
      );
      if (yes == true) {
        unawaited(ctl.accept());
      } else {
        ctl.decline();
      }
    } finally {
      _asking = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<UpdateState>(updateProvider, (previous, next) {
      if (previous?.phase != next.phase || previous?.offer?.build != next.offer?.build) unawaited(_ask(next));
    });
    return widget.child;
  }
}
