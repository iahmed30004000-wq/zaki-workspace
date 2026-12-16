import 'dart:async';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';

import 'app.dart';
import 'config/app_config.dart';
import 'crash/crash_reporter.dart';
import 'chat/platform.dart';
import 'chat/platform_real.dart';
import 'chat/voice/speech_engine_real.dart';
import 'chat/voice/speech_state.dart';
import 'crash/crash_store.dart';
import 'desktop/desktop_shell.dart';
import 'desktop/window_controls.dart';
import 'desktop/window_state.dart';
import 'lock/app_lock.dart';
import 'net/http_workspace_api.dart';
import 'net/secure_cookie_storage.dart';
import 'providers.dart';
import 'store/kv_store.dart';
import 'update/app_updater.dart';

/// `--dart-define=BASE_URL=…` points a build at a local copy of the site (development only); without it the app talks to the real site.
const String _baseFromDefine = String.fromEnvironment('BASE_URL');

/// Starts the app for one flavour: builds the real pieces, installs the crash catcher, and runs. An error nobody caught is written to the crash store.
Future<void> bootstrap(Flavor flavor, {List<String> args = const <String>[]}) async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = AppConfig.forFlavor(flavor, baseUrl: _baseFromDefine.isEmpty ? null : _baseFromDefine);
  final info = await PackageInfo.fromPlatform();
  final support = await getApplicationSupportDirectory();
  final store = CrashStore(Directory('${support.path}/client-errors'));
  final appInfo = appInfoOf(version: info.version, versionCode: int.tryParse(info.buildNumber) ?? 0);
  final temp = await getTemporaryDirectory();
  final jar = PersistCookieJar(storage: SecureCookieStorage());
  final api = HttpWorkspaceApi(config: config, jar: jar, userAgent: userAgentOf(info.version, Platform.operatingSystem), resume: FileKvStore(Directory('${support.path}/uploads')));
  final reporter = CrashReporter(store: store, info: appInfo, send: api.sendClientErrors)..install();

  // Windows: the program stays after its window is closed (a call still rings); started by Windows at sign-in it opens with no window
  final shell = WindowsShell(store: WindowStateStore(Directory('${support.path}/window')));
  if (Platform.isWindows) await shell.start(hidden: startedHidden(args));

  await runZonedGuarded<Future<void>>(
    () async {
      runApp(ProviderScope(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          workspaceApiProvider.overrideWithValue(api),
          crashStoreProvider.overrideWithValue(store),
          appInfoProvider.overrideWithValue(appInfo),
          kvStoreProvider.overrideWithValue(FileKvStore(Directory('${support.path}/cache'))),
          mediaDirProvider.overrideWithValue(Directory('${temp.path}/media')),
          mediaPickerProvider.overrideWithValue(SystemMediaPicker()),
          voiceRecorderProvider.overrideWithValue(SystemVoiceRecorder(dir: Directory('${temp.path}/voice'), joiner: Platform.isAndroid ? SystemAudioJoiner() : null)),
          audioPlaybackProvider.overrideWithValue(SystemAudioPlayback()),
          speechEngineProvider.overrideWithValue(SystemSpeechEngine()),
          fileOpenerProvider.overrideWithValue(SystemFileOpener()),
          updateDirProvider.overrideWithValue(Directory('${temp.path}/updates')),
          lockStoreProvider.overrideWithValue(SecureLockStore()),
          authenticatorProvider.overrideWithValue(LocalAuthenticator()),
          if (Platform.isWindows) desktopShellProvider.overrideWithValue(shell),
          if (Platform.isWindows) windowControlsProvider.overrideWithValue(WindowManagerControls()),
          if (Platform.isWindows) ownTitleBarProvider.overrideWithValue(shell.ownsTitleBar),
        ],
        child: const ZakiApp(),
      ));
    },
    (error, stack) => reporter.record('CRASH', error, stack, where: 'zone'),
  );
}
