import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/config/app_config.dart';
import 'package:zaki_workspace/src/crash/crash_reporter.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/providers.dart';
import 'package:zaki_workspace/src/store/kv_store.dart';
import 'package:zaki_workspace/src/update/about_app.dart';
import 'package:zaki_workspace/src/update/app_updater.dart';
import 'package:zaki_workspace/src/update/update_card.dart';
import 'package:zaki_workspace/src/update/update_models.dart';

const String feed = AppConfig.updateFeed;
final List<int> goodBytes = utf8.encode('the-new-apk-bytes' * 20);
final String goodHash = sha256.convert(goodBytes).toString();

Map<String, dynamic> manifestOf({int build = 130, String? hash, int? size, String name = '5.0.0', String file = 'zaki-prod.apk'}) => <String, dynamic>{
      'schema': 1,
      'build': build,
      'name': name,
      'tag': 'flutter-latest',
      'publishedAt': '2026-12-16T00:00:00.000Z',
      'android': <String, dynamic>{
        'prod': <String, dynamic>{'file': file, 'sha256': hash ?? goodHash, 'size': size ?? goodBytes.length},
        'next': <String, dynamic>{'file': 'zaki-next.apk', 'sha256': hash ?? goodHash, 'size': size ?? goodBytes.length},
      },
    };

class FakeSource implements UpdateSource {
  Object? answer;
  List<int> body = goodBytes;
  bool finishes = true;
  int manifestCalls = 0;
  int? askedMax;
  final List<Uri> downloads = <Uri>[];

  @override
  Future<Object?> manifest(String f) async {
    manifestCalls++;
    expect(f, feed);
    return answer;
  }

  @override
  Future<bool> download(Uri url, File to, int maxBytes, void Function(int bytes) onBytes) async {
    downloads.add(url);
    askedMax = maxBytes;
    await to.parent.create(recursive: true);
    await to.writeAsBytes(body);
    onBytes(body.length);
    return finishes;
  }
}

class FakeInstaller implements ApkInstaller {
  FakeInstaller({this.available = true, this.kind = 'apk'});
  final String kind;
  @override
  final bool available;
  @override
  String get fileKind => kind;
  InstallStart answer = InstallStart.started;
  final List<String> installed = <String>[];
  int settingsOpened = 0;

  @override
  Future<InstallStart> install(String path, {int build = 0}) async {
    installed.add(path);
    return answer;
  }

  @override
  Future<void> openPermissionSettings() async => settingsOpened++;
}

({ProviderContainer c, FakeSource source, FakeInstaller installer, Directory dir, MemoryKvStore kv}) make({int installedBuild = 100, bool available = true, Flavor flavor = Flavor.prod, MemoryKvStore? kv, String kind = 'apk'}) {
  final source = FakeSource();
  final installer = FakeInstaller(available: available, kind: kind);
  final dir = Directory.systemTemp.createTempSync('zk-update-');
  addTearDown(() => dir.existsSync() ? dir.deleteSync(recursive: true) : null);
  final store = kv ?? MemoryKvStore();
  final c = ProviderContainer(overrides: <Override>[
    updateSourceProvider.overrideWithValue(source),
    apkInstallerProvider.overrideWithValue(installer),
    updateDirProvider.overrideWithValue(Directory('${dir.path}/updates')),
    kvStoreProvider.overrideWithValue(store),
    appConfigProvider.overrideWithValue(AppConfig.forFlavor(flavor)),
    appInfoProvider.overrideWithValue(AppInfo(version: '5.0.0', versionCode: installedBuild, device: 'test', osVersion: 'test')),
  ]);
  addTearDown(c.dispose);
  return (c: c, source: source, installer: installer, dir: dir, kv: store);
}

void main() {
  group('the newest-version file (latest.json)', () {
    test('an exact manifest gives the file beside it on the same release, for the flavour asked', () {
      final o = offerOf(manifestOf(), flavor: 'prod', feed: feed)!;
      expect(o.build, 130);
      expect(o.name, '5.0.0');
      expect(o.url.toString(), '$feed/zaki-prod.apk');
      expect(offerOf(manifestOf(), flavor: 'next', feed: feed)!.url.toString(), '$feed/zaki-next.apk');
    });

    test('anything that does not look exactly right gives no offer: a path in the file name, a short hash, a huge or empty size, another schema, a plain-http feed', () {
      for (final bad in <Map<String, dynamic>>[
        manifestOf(file: '../evil.apk'),
        manifestOf(file: 'a/b.apk'),
        manifestOf(file: 'zaki.exe'),
        manifestOf(hash: 'abc'),
        manifestOf(size: 0),
        manifestOf(size: maxUpdateBytes + 1),
        manifestOf(build: 0),
        manifestOf(name: 'five'),
        <String, dynamic>{...manifestOf(), 'schema': 2},
      ]) {
        expect(offerOf(bad, flavor: 'prod', feed: feed), isNull, reason: '$bad');
      }
      expect(offerOf(manifestOf(), flavor: 'prod', feed: 'http://example.com/x'), isNull);
      expect(offerOf('nope', flavor: 'prod', feed: feed), isNull);
      expect(offerOf(<String, dynamic>{...manifestOf(), 'android': <String, dynamic>{}}, flavor: 'prod', feed: feed), isNull);
    });
  });

  group('the Windows program\'s own update', () {
    final withWindows = <String, dynamic>{
      ...manifestOf(),
      'windows': <String, dynamic>{'file': 'zaki-windows-setup.exe', 'sha256': goodHash, 'size': goodBytes.length},
    };
    const thumb = 'AB12CD34EF56AB12CD34EF56AB12CD34EF56AB12';

    test('the manifest\'s `windows` entry is the offer for the program; a phone file name or a path there is no offer; no entry is no offer', () {
      final o = offerOf(withWindows, flavor: 'next', feed: feed, windows: true)!;
      expect(o.file, 'zaki-windows-setup.exe');
      expect(o.url.toString(), '$feed/zaki-windows-setup.exe');
      expect(offerOf(manifestOf(), flavor: 'next', feed: feed, windows: true), isNull, reason: 'an unsigned build publishes no Windows file');
      for (final bad in <String>['zaki.apk', '../zaki-windows-setup.exe', 'a/b.exe']) {
        final m = <String, dynamic>{...withWindows, 'windows': <String, dynamic>{'file': bad, 'sha256': goodHash, 'size': goodBytes.length}};
        expect(offerOf(m, flavor: 'next', feed: feed, windows: true), isNull, reason: bad);
      }
      expect(offerOf(withWindows, flavor: 'next', feed: feed)!.file, 'zaki-next.apk', reason: 'the phone still reads its own file');
    });

    test('the updater downloads the installer file and keeps it as an .exe', () async {
      final t = make(kind: 'exe');
      t.source.answer = withWindows;
      await t.c.read(updateProvider.notifier).check();
      final s = t.c.read(updateProvider);
      expect(s.phase, UpdatePhase.ready);
      expect(s.path, endsWith('.exe'));
      expect(t.source.downloads.single.toString(), '$feed/zaki-windows-setup.exe');
    });

    test('a build with no pinned certificate never updates itself; a thumbprint of the wrong shape is no thumbprint', () {
      expect(WindowsInstaller(thumbprint: '').available, isFalse);
      expect(WindowsInstaller(thumbprint: 'not-a-thumbprint').available, isFalse);
      expect(WindowsInstaller(thumbprint: thumb).available, isTrue);
    });

    test('the installer is run, silently, only when Windows reads it as signed by the pinned certificate; then the program leaves', () async {
      final seen = <Map<String, String>>[];
      final scripts = <String>[];
      final launched = <List<String>>[];
      var left = -1;
      var code = 0;
      final w = WindowsInstaller(
        thumbprint: thumb,
        stage: (f) async => r'C:\run\zaki-windows-setup.exe',
        run: (exe, args, env) async {
          scripts.add(args.last);
          seen.add(env);
          expect(exe, endsWith('powershell.exe'));
          return code;
        },
        launch: (exe, args) async => launched.add(<String>[exe, ...args]),
        quit: (c) => left = c,
      );
      expect(await w.install(r'C:\u\zaki-130.exe', build: 130), InstallStart.started);
      expect(seen.single['ZAKI_PINNED'], thumb, reason: 'the pinned thumbprint is what is compared');
      expect(seen.single['ZAKI_BUILD'], '130', reason: 'the stamped build must be the offered one');
      expect(seen.single['ZAKI_UPDATE_FILE'], r'C:\run\zaki-windows-setup.exe', reason: 'the copy is checked and the copy is run');
      expect(launched.single, <String>[r'C:\run\zaki-windows-setup.exe', '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/CLOSEAPPLICATIONS']);
      expect(left, 0);

      launched.clear();
      left = -1;
      code = 1;
      expect(await w.install(r'C:\u\zaki-130.exe', build: 130), InstallStart.noFile, reason: 'another signer, no signature, a changed file or another build');
      expect(launched, isEmpty);
      expect(left, -1);
    });

    test('the check accepts «Valid» and «NotTrusted» only: never «UnknownError», never a changed file; the path is never inside the script', () {
      const s = WindowsInstaller.script;
      expect(s, contains("'Valid'"));
      expect(s, contains("'NotTrusted'"));
      expect(s, isNot(contains('UnknownError')));
      expect(s, isNot(contains('HashMismatch')));
      expect(s, contains(r'$env:ZAKI_UPDATE_FILE'));
      expect(s, contains('SignerCertificate.Thumbprint'));
      expect(s, contains('FileVersion'));
    });

    test('no build number to compare, or an unstaged file, is no install', () async {
      var ran = false;
      final w = WindowsInstaller(thumbprint: thumb, stage: (f) async => 'x.exe', run: (e, a, v) async {
        ran = true;
        return 0;
      });
      expect(await w.install(r'C:\u\a.exe'), InstallStart.noFile);
      expect(ran, isFalse);
      final failing = WindowsInstaller(thumbprint: thumb, stage: (f) async => throw const FileSystemException('gone'), run: (e, a, v) async => 0);
      expect(await failing.install(r'C:\u\a.exe', build: 5), InstallStart.noFile);
    });
  });

  group('redirects', () {
    test('only https and GitHub\'s own hosts are followed, relative ones resolve against the page', () {
      final from = Uri.parse('$feed/zaki-prod.apk');
      expect(redirectTarget(from, 'https://release-assets.githubusercontent.com/x/y')?.host, 'release-assets.githubusercontent.com');
      expect(redirectTarget(from, 'https://objects.githubusercontent.com/x')?.host, 'objects.githubusercontent.com');
      expect(redirectTarget(from, '/other')?.host, 'github.com');
      expect(redirectTarget(from, 'http://objects.githubusercontent.com/x'), isNull);
      expect(redirectTarget(from, 'https://evil.example.com/x'), isNull);
      expect(redirectTarget(from, 'https://githubusercontent.com.evil.com/x'), isNull);
      expect(redirectTarget(from, null), isNull);
      expect(redirectTarget(from, ''), isNull);
      expect(updateHostAllowed(Uri.parse('http://github.com/x')), isFalse);
    });
  });

  group('the updater', () {
    test('a newer build is downloaded, checked, and kept ready; one press hands it to the installer', () async {
      final t = make();
      t.source.answer = manifestOf();
      await t.c.read(updateProvider.notifier).check();
      final s = t.c.read(updateProvider);
      expect(s.phase, UpdatePhase.ready);
      expect(s.offer!.name, '5.0.0');
      expect(File(s.path!).readAsBytesSync(), goodBytes);
      expect(t.source.downloads.single.toString(), '$feed/zaki-prod.apk');
      expect(t.source.askedMax, goodBytes.length, reason: 'the download is cut at the size the manifest declared');
      expect(t.installer.installed, isEmpty, reason: 'it never installs by itself: the person presses');

      await t.c.read(updateProvider.notifier).install();
      expect(t.installer.installed.single, s.path);
    });

    test('the experimental app reads its own file', () async {
      final t = make(flavor: Flavor.next);
      t.source.answer = manifestOf();
      await t.c.read(updateProvider.notifier).check();
      expect(t.source.downloads.single.toString(), '$feed/zaki-next.apk');
    });

    test('the same build or an older one: nothing is downloaded, nothing is shown', () async {
      final t = make(installedBuild: 130);
      t.source.answer = manifestOf(build: 130);
      await t.c.read(updateProvider.notifier).check();
      expect(t.c.read(updateProvider).phase, UpdatePhase.none);
      expect(t.source.downloads, isEmpty);
    });

    test('a file whose hash is not the manifest\'s is thrown away and never handed to the installer', () async {
      final t = make();
      t.source.answer = manifestOf(hash: 'f' * 64);
      await t.c.read(updateProvider.notifier).check();
      expect(t.c.read(updateProvider).phase, UpdatePhase.failed);
      expect(Directory('${t.dir.path}/updates').listSync(), isEmpty);
      await t.c.read(updateProvider.notifier).install();
      expect(t.installer.installed, isEmpty);
    });

    test('a download that does not finish fails, and «جرّب» starts it again', () async {
      final t = make();
      t.source.answer = manifestOf();
      t.source.finishes = false;
      await t.c.read(updateProvider.notifier).check();
      expect(t.c.read(updateProvider).phase, UpdatePhase.failed);
      t.source.finishes = true;
      await t.c.read(updateProvider.notifier).retry();
      expect(t.c.read(updateProvider).phase, UpdatePhase.ready);
    });

    test('without the permission to install the phone\'s own settings page is opened, and a second press installs', () async {
      final t = make();
      t.source.answer = manifestOf();
      await t.c.read(updateProvider.notifier).check();
      t.installer.answer = InstallStart.noPermission;
      await t.c.read(updateProvider.notifier).install();
      expect(t.c.read(updateProvider).phase, UpdatePhase.needsPermission);
      expect(t.installer.settingsOpened, 1);
      t.installer.answer = InstallStart.started;
      await t.c.read(updateProvider.notifier).install();
      expect(t.installer.installed, hasLength(2));
      expect(t.c.read(updateProvider).phase, UpdatePhase.ready);
    });

    test('it looks once in six hours, not at every opening; an unreachable feed is not counted as a look', () async {
      final t = make();
      t.source.answer = null;
      await t.c.read(updateProvider.notifier).check();
      expect(t.source.manifestCalls, 1);
      await t.c.read(updateProvider.notifier).check();
      expect(t.source.manifestCalls, 2, reason: 'nothing was seen, so the next opening looks again');
      t.source.answer = manifestOf(build: 100);
      await t.c.read(updateProvider.notifier).check();
      await t.c.read(updateProvider.notifier).check();
      expect(t.source.manifestCalls, 3, reason: 'seen once: the next opening within six hours does not ask again');
      await t.c.read(updateProvider.notifier).check(force: true);
      expect(t.source.manifestCalls, 4);
    });

    test('where an app cannot install itself (not Android) it does nothing at all', () async {
      final t = make(available: false);
      t.source.answer = manifestOf();
      await t.c.read(updateProvider.notifier).check();
      expect(t.source.manifestCalls, 0);
      expect(t.c.read(updateProvider).phase, UpdatePhase.none);
    });

    test('an older download left in the folder is removed when a newer one is fetched', () async {
      final t = make();
      Directory('${t.dir.path}/updates').createSync(recursive: true);
      File('${t.dir.path}/updates/zaki-90.apk').writeAsBytesSync(<int>[1, 2, 3]);
      t.source.answer = manifestOf();
      await t.c.read(updateProvider.notifier).check();
      expect(Directory('${t.dir.path}/updates').listSync().map((e) => e.path.split('/').last), <String>['zaki-130.apk']);
    });
  });

  group('the card on «المزيد»', () {
    Future<({FakeSource source, FakeInstaller installer})> pumpCard(WidgetTester tester, void Function(FakeSource s) setUp, {int installedBuild = 100}) async {
      final t = make(installedBuild: installedBuild);
      setUp(t.source);
      await tester.pumpWidget(UncontrolledProviderScope(container: t.c, child: const MaterialApp(home: Scaffold(body: UpdateCard()))));
      await tester.runAsync(() => t.c.read(updateProvider.notifier).check());
      await tester.pump();
      return (source: t.source, installer: t.installer);
    }

    testWidgets('nothing is drawn while the app is up to date', (tester) async {
      await pumpCard(tester, (s) => s.answer = manifestOf(build: 100));
      expect(find.byKey(const Key('update-card')), findsNothing);
    });

    testWidgets('a ready update says the version and has one «ثبّت» button that installs', (tester) async {
      final r = await pumpCard(tester, (s) => s.answer = manifestOf());
      expect(find.byKey(const Key('update-card')), findsOneWidget);
      expect(find.text(tr('appupdate.version', <String, Object?>{'name': '5.0.0'})), findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('update-install')));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      expect(r.installer.installed, hasLength(1));
    });

    testWidgets('a failed download says so and offers «جرّب»', (tester) async {
      await pumpCard(tester, (s) {
        s.answer = manifestOf(hash: 'f' * 64);
      });
      expect(find.byKey(const Key('update-failed')), findsOneWidget);
      expect(find.byKey(const Key('update-retry')), findsOneWidget);
    });
  });

  group('«عن التطبيق»: the version and «شيّك على تحديث»', () {
    Future<({FakeSource source, FakeInstaller installer, ProviderContainer c})> pumpAbout(WidgetTester tester, {bool available = true, Object? answer, int installedBuild = 100}) async {
      final t = make(installedBuild: installedBuild, available: available);
      t.source.answer = answer;
      await tester.pumpWidget(UncontrolledProviderScope(container: t.c, child: const MaterialApp(home: Scaffold(body: Column(children: <Widget>[AboutAppCard(), UpdateCard()])))));
      return (source: t.source, installer: t.installer, c: t.c);
    }

    Future<void> press(WidgetTester tester) async {
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('about-check')));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pump();
    }

    testWidgets('it says the installed version with its build, and a button', (tester) async {
      await pumpAbout(tester, answer: manifestOf(build: 100));
      expect(find.text(tr('appshell.about.title')), findsOneWidget);
      expect(find.text(tr('appshell.about.version', <String, Object?>{'version': '5.0.0', 'build': 100})), findsOneWidget);
      expect(find.byKey(const Key('about-check')), findsOneWidget);
    });

    testWidgets('the newest version says «you have the newest»', (tester) async {
      final r = await pumpAbout(tester, answer: manifestOf(build: 100));
      await press(tester);
      expect(find.text(tr('appshell.about.up_to_date')), findsOneWidget);
      expect(r.source.downloads, isEmpty);
    });

    testWidgets('a newer one is downloaded and shown in the update card right under it, ready to install', (tester) async {
      final r = await pumpAbout(tester, answer: manifestOf());
      await press(tester);
      expect(find.byKey(const Key('update-card')), findsOneWidget);
      expect(find.text(tr('appshell.about.found', <String, Object?>{'name': '5.0.0'})), findsOneWidget);
      expect(r.source.downloads, hasLength(1));
    });

    testWidgets('the person\'s own look ignores the six-hour rest', (tester) async {
      final r = await pumpAbout(tester, answer: manifestOf(build: 100));
      await press(tester);
      await press(tester);
      expect(r.source.manifestCalls, 2);
    });

    testWidgets('an unreachable place of updates is said, in the danger colour\'s line, and asked again on the next press', (tester) async {
      final r = await pumpAbout(tester, answer: null);
      await press(tester);
      expect(find.text(tr('appshell.about.unreachable')), findsOneWidget);
      r.source.answer = manifestOf(build: 100);
      await press(tester);
      expect(find.text(tr('appshell.about.up_to_date')), findsOneWidget);
    });

    testWidgets('where the app cannot update itself it says so and has no button', (tester) async {
      await pumpAbout(tester, available: false, answer: manifestOf());
      expect(find.byKey(const Key('about-check')), findsNothing);
      expect(find.byKey(const Key('about-manual')), findsOneWidget);
      expect(find.text(tr('appshell.about.version', <String, Object?>{'version': '5.0.0', 'build': 100})), findsOneWidget);
    });
  });
}
