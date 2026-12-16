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
      await t.c.read(updateProvider.notifier).download();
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
    test('a newer build is only OFFERED at first; the yes downloads it, checks it, and keeps it ready; one press hands it to the installer', () async {
      final t = make();
      t.source.answer = manifestOf();
      await t.c.read(updateProvider.notifier).check();
      expect(t.c.read(updateProvider).phase, UpdatePhase.offered);
      expect(t.source.downloads, isEmpty, reason: 'nothing is downloaded before the person says yes');
      await t.c.read(updateProvider.notifier).download();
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
      await t.c.read(updateProvider.notifier).download();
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
      await t.c.read(updateProvider.notifier).download();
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
      await t.c.read(updateProvider.notifier).download();
      expect(t.c.read(updateProvider).phase, UpdatePhase.failed);
      t.source.finishes = true;
      await t.c.read(updateProvider.notifier).retry();
      expect(t.c.read(updateProvider).phase, UpdatePhase.ready);
    });

    test('without the permission to install the phone\'s own settings page is opened, and a second press installs', () async {
      final t = make();
      t.source.answer = manifestOf();
      await t.c.read(updateProvider.notifier).check();
      await t.c.read(updateProvider.notifier).download();
      t.installer.answer = InstallStart.noPermission;
      await t.c.read(updateProvider.notifier).install();
      expect(t.c.read(updateProvider).phase, UpdatePhase.needsPermission);
      expect(t.installer.settingsOpened, 1);
      t.installer.answer = InstallStart.started;
      await t.c.read(updateProvider.notifier).install();
      expect(t.installer.installed, hasLength(2));
      expect(t.c.read(updateProvider).phase, UpdatePhase.ready);
    });

    test('it looks once an hour when the app only comes back to the front; opening the app and the hourly look always look; an unreachable feed is not counted as a look', () async {
      final t = make();
      t.source.answer = null;
      await t.c.read(updateProvider.notifier).check();
      expect(t.source.manifestCalls, 1);
      await t.c.read(updateProvider.notifier).check();
      expect(t.source.manifestCalls, 2, reason: 'nothing was seen, so the next opening looks again');
      t.source.answer = manifestOf(build: 100);
      await t.c.read(updateProvider.notifier).check();
      await t.c.read(updateProvider.notifier).check();
      expect(t.source.manifestCalls, 3, reason: 'seen once: coming back to the front within the hour does not ask again');
      await t.c.read(updateProvider.notifier).check(onOpen: true);
      expect(t.source.manifestCalls, 4, reason: 'opening the app always looks');
      await t.c.read(updateProvider.notifier).check(force: true);
      expect(t.source.manifestCalls, 5);
      expect(updateLookEvery, const Duration(hours: 1));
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
      await t.c.read(updateProvider.notifier).download();
      expect(Directory('${t.dir.path}/updates').listSync().map((e) => e.path.split('/').last), <String>['zaki-130.apk']);
    });
  });

  group('the card on «المزيد»', () {
    Future<({FakeSource source, FakeInstaller installer})> pumpCard(WidgetTester tester, void Function(FakeSource s) setUp, {int installedBuild = 100, bool yes = true}) async {
      final t = make(installedBuild: installedBuild);
      setUp(t.source);
      await tester.pumpWidget(UncontrolledProviderScope(container: t.c, child: const MaterialApp(home: Scaffold(body: UpdateCard()))));
      await tester.runAsync(() async {
        await t.c.read(updateProvider.notifier).check();
        // the person said yes in the window: it is downloaded
        if (yes && t.c.read(updateProvider).phase == UpdatePhase.offered) await t.c.read(updateProvider.notifier).download();
      });
      await tester.pump();
      return (source: t.source, installer: t.installer);
    }

    testWidgets('nothing is drawn while the app is up to date', (tester) async {
      await pumpCard(tester, (s) => s.answer = manifestOf(build: 100));
      expect(find.byKey(const Key('update-card')), findsNothing);
    });

    testWidgets('an offered update says so and has «نزّل وثبّت», which downloads it and hands it to the installer', (tester) async {
      final r = await pumpCard(tester, (s) => s.answer = manifestOf(), yes: false);
      expect(find.byKey(const Key('update-accept')), findsOneWidget);
      expect(r.source.downloads, isEmpty);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('update-accept')));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      expect(r.source.downloads, hasLength(1));
      expect(r.installer.installed, hasLength(1), reason: 'one yes downloads and installs');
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

    testWidgets('a newer one is offered in the update card right under it (nothing is downloaded before the yes)', (tester) async {
      final r = await pumpAbout(tester, answer: manifestOf());
      await press(tester);
      expect(find.byKey(const Key('update-card')), findsOneWidget);
      expect(find.text(tr('appshell.about.found', <String, Object?>{'name': '5.0.0'})), findsOneWidget);
      expect(r.source.downloads, isEmpty);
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

  group('the window that asks by itself', () {
    Future<({ProviderContainer c, FakeSource source, FakeInstaller installer})> open(WidgetTester tester, {ProviderContainer? same, Object? answer}) async {
      final t = make();
      t.source.answer = answer ?? manifestOf();
      await tester.pumpWidget(UncontrolledProviderScope(container: t.c, child: const MaterialApp(home: UpdateLayer(child: Scaffold(body: Text('home'))))));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
      return (c: t.c, source: t.source, installer: t.installer);
    }

    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
    }

    testWidgets('a new version opens a window by itself: «في تحديث جديد (النسخة …) — نزّله؟» with «نزّل وثبّت» and «مش هلق»; nothing is downloaded yet', (tester) async {
      final r = await open(tester);
      expect(find.byKey(const Key('update-dialog')), findsOneWidget);
      expect(find.text(tr('appupdate.dialog.body', <String, Object?>{'name': '5.0.0'})), findsOneWidget);
      expect(find.text(tr('appupdate.dialog.now')), findsOneWidget);
      expect(find.text(tr('appupdate.dialog.later')), findsOneWidget);
      expect(r.source.downloads, isEmpty);
      await close(tester);
    });

    testWidgets('«نزّل وثبّت»: it downloads, checks and hands the file to the installer, with no other press', (tester) async {
      final r = await open(tester);
      await tester.tap(find.byKey(const Key('update-now')));
      await tester.pumpAndSettle();
      // the file work is real, its continuations are the test clock's: take turns
      for (var i = 0; i < 30; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await tester.pump();
      }
      expect(r.source.downloads, hasLength(1));
      expect(r.installer.installed, hasLength(1));
      await close(tester);
    });

    testWidgets('«مش هلق»: it is not asked again in this run (a look, an hour later, says nothing), and asked again when the app is opened again', (tester) async {
      final r = await open(tester);
      await tester.tap(find.byKey(const Key('update-later')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('update-dialog')), findsNothing);
      expect(r.source.downloads, isEmpty);
      expect(r.c.read(updateProvider.notifier).declinedBuild, 130);
      await r.c.read(updateProvider.notifier).check();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('update-dialog')), findsNothing);
      await close(tester);
      // the next opening of the app (a new run): it asks again
      await open(tester);
      expect(find.byKey(const Key('update-dialog')), findsOneWidget);
      await close(tester);
    });

    testWidgets('an app that is up to date says nothing', (tester) async {
      await open(tester, answer: manifestOf(build: 100));
      expect(find.byKey(const Key('update-dialog')), findsNothing);
      await close(tester);
    });
  });
}
