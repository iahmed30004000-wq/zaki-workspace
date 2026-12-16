import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/i18n/strings.g.dart';
import 'package:zaki_workspace/src/theme/glass.dart' show selectionOn;
import 'package:zaki_workspace/src/theme/palettes.g.dart';
import 'package:zaki_workspace/src/theme/zk_theme.dart';

List<File> dartFiles(String dir) => Directory(dir).listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')).toList();

void main() {
  group('the words', () {
    test('every key the code reads exists in the site\'s dictionary (the generated file)', () {
      final key = RegExp(r"'((?:appshell|applock|onboarding|auth|login|password|common|client_errors|chath|chatui|chatc|outbox|format|time|chatalb|gifs|tgvoice|chatemoji|unit)\.[A-Za-z0-9_.]+|chat\.[A-Za-z0-9_.]+|forbidden|validation\.failed|invalid_credentials)'");
      final missing = <String>[];
      for (final f in dartFiles('lib').where((f) => !f.path.endsWith('.g.dart'))) {
        for (final m in key.allMatches(f.readAsStringSync())) {
          if (m.group(1)!.endsWith('.dart') || m.group(1)!.endsWith('.')) continue; // an import path or a prefix test (`startsWith('chat.f.')`), not a word
          // a plural base («chatc.members») is read through trPlural: its four forms exist
          if (!zkStrings.containsKey(m.group(1)) && !zkStrings.containsKey('${m.group(1)}.one')) missing.add('${f.path}: ${m.group(1)}');
        }
      }
      expect(missing, isEmpty);
    });

    test('there is no English on screen: a sentence holds no Latin letter outside its {placeholders} and the product name «Zaki Team»', () {
      final offenders = <String>[];
      zkStrings.forEach((k, v) {
        if (RegExp(r'[A-Za-z]').hasMatch(v.replaceAll(RegExp(r'\{[a-z]+\}'), '').replaceAll('Zaki Team', ''))) offenders.add(k);
      });
      expect(offenders, isEmpty);
    });

    test('no screen writes an Arabic sentence by hand: every Arabic literal lives in the generated file', () {
      final arabic = RegExp(r"'[^']*[؀-ۿ][^']*'");
      final offenders = <String>[];
      for (final f in dartFiles('lib').where((f) => !f.path.endsWith('.g.dart'))) {
        for (final line in f.readAsLinesSync()) {
          final code = line.contains('//') ? line.substring(0, line.indexOf('//')) : line;
          if (arabic.hasMatch(code)) offenders.add('${f.path}: ${line.trim()}');
        }
      }
      expect(offenders, isEmpty);
    });
  });

  group('the look', () {
    test('every theme of the site becomes a Material theme whose roles keep their meaning', () {
      expect(zkThemes, isNotEmpty);
      for (final t in zkThemes) {
        final m = materialThemeOf(t);
        expect(m.colorScheme.primary, t.colors.accent, reason: t.key);
        expect(m.colorScheme.onPrimary, t.colors.accentFg, reason: t.key);
        expect(m.colorScheme.error, t.colors.danger, reason: t.key);
        expect(m.colorScheme.surface, t.colors.surface, reason: t.key);
        expect(m.colorScheme.onSurface, t.colors.fg, reason: t.key);
        expect(m.colorScheme.outline, t.colors.border, reason: t.key);
        expect(m.colorScheme.brightness, t.dark ? Brightness.dark : Brightness.light, reason: t.key);
        // the chosen thing (a chip, a tonal button, a menu's current line) is the accent at 15%, never the gold of accent-2
        final chosen = selectionOn(t.colors, t.colors.surface);
        expect(m.colorScheme.secondaryContainer, chosen.fill, reason: t.key);
        expect(m.colorScheme.onSecondaryContainer, chosen.ink, reason: t.key);
        expect(m.textTheme.headlineSmall?.fontFamily, t.kufiHeadings ? kufiFont : bodyFont, reason: t.key);
      }
    });
    test('the default theme exists, and an unknown or retired key is the default', () {
      expect(themeOf(defaultThemeKey).key, defaultThemeKey);
      expect(themeOf('nope').key, defaultThemeKey);
      expect(themeOf(null).key, defaultThemeKey);
    });
    test('the theme of the person follows theirs; «system» and an unknown key mean the default', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final ctl = c.read(themeKeyProvider.notifier);
      final other = zkThemes.firstWhere((t) => t.key != defaultThemeKey).key;
      ctl.follow(other);
      expect(c.read(themeKeyProvider), other);
      ctl.follow('system');
      expect(c.read(themeKeyProvider), defaultThemeKey);
      ctl.follow(other);
      ctl.follow('retired-theme');
      expect(c.read(themeKeyProvider), defaultThemeKey);
    });
    test('the fonts the theme names are declared in pubspec and exist on disk', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      for (final family in [bodyFont, kufiFont]) {
        expect(pubspec, contains('family: $family'));
      }
      final assets = RegExp(r'asset: (assets/fonts/[^\s]+)').allMatches(pubspec).map((m) => m.group(1)!).toList();
      expect(assets, hasLength(5));
      for (final a in assets) {
        expect(File(a).existsSync(), isTrue, reason: a);
        expect(File(a).lengthSync(), greaterThan(10000), reason: a);
      }
    });
  });

  group('the Android host', () {
    test('two flavours: the real id for prod, its own id for the experimental one', () {
      final gradle = File('android/app/build.gradle.kts').readAsStringSync();
      expect(gradle, contains('applicationId = "io.zakiai.workspace"'));
      expect(gradle, contains('applicationId = "io.zakiai.workspace.next"'));
      expect(gradle, contains('Zaki Team — تجريبي'));
    });
    test('the real id is never shipped debug-signed, and the signing key comes from the environment, never a file in git', () {
      final gradle = File('android/app/build.gradle.kts').readAsStringSync();
      expect(gradle, contains('ZAKI_KEYSTORE_FILE'));
      expect(gradle, contains('assembleProdRelease'));
      expect(gradle, contains('never debug-signed'));
      expect(gradle, isNot(contains('storePassword = "')));
    });
    test('the manifest: internet, the fingerprint, the microphone, and what a call needs (as the Kotlin app) — nothing else; no backup, https only', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(RegExp(r'uses-permission android:name="([^"]+)"').allMatches(manifest).map((m) => m.group(1)), unorderedEquals([
        'android.permission.INTERNET',
        'android.permission.USE_BIOMETRIC',
        'android.permission.RECORD_AUDIO',
        // a call (F5): the camera, the sound's route and headsets, the network's state, and the service that keeps a call while the screen is off
        'android.permission.CAMERA',
        'android.permission.FOREGROUND_SERVICE_MEDIA_PROJECTION',
        'android.permission.MODIFY_AUDIO_SETTINGS',
        'android.permission.ACCESS_NETWORK_STATE',
        'android.permission.CHANGE_NETWORK_STATE',
        'android.permission.BLUETOOTH',
        'android.permission.BLUETOOTH_CONNECT',
        'android.permission.FOREGROUND_SERVICE',
        'android.permission.FOREGROUND_SERVICE_MICROPHONE',
        'android.permission.FOREGROUND_SERVICE_CAMERA',
        // the ring of an incoming call while the app is open (F5b) shakes the phone
        'android.permission.VIBRATE',
        // the live line (F0b): a notification (Android 13 asks first), its remote-messaging service (Android 14), and its return after the phone starts
        'android.permission.POST_NOTIFICATIONS',
        'android.permission.FOREGROUND_SERVICE_REMOTE_MESSAGING',
        'android.permission.RECEIVE_BOOT_COMPLETED',
        // the app updates itself: the system's install box for a signed file it downloaded and checked
        'android.permission.REQUEST_INSTALL_PACKAGES',
        // a call opens its own screen over the lock screen, like the phone's own calls
        'android.permission.USE_FULL_SCREEN_INTENT',
      ]));
      expect(manifest, contains('android:name="android.permission.BLUETOOTH" android:maxSdkVersion="30"'), reason: 'the old Bluetooth permission only where BLUETOOTH_CONNECT does not exist');
      expect(manifest, contains('android:name="android.hardware.camera" android:required="false"'), reason: 'a phone without a camera still installs the app');
      expect(manifest, contains('android:allowBackup="false"'));
      expect(manifest, contains('android:usesCleartextTraffic="false"'));
      expect(manifest, contains('@string/app_name'));
    });

    test('the update installer hands out only an .apk inside cache/updates, through a provider that is not exported, and writes no sentence', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifest, contains('androidx.core.content.FileProvider'));
      expect(manifest, contains('android:authorities="\${applicationId}.updates"'));
      expect(manifest, contains('@xml/update_paths'));
      final provider = manifest.substring(manifest.indexOf('<provider'), manifest.indexOf('</provider>'));
      expect(provider, contains('android:exported="false"'));
      expect(File('android/app/src/main/res/xml/update_paths.xml').readAsStringSync(), contains('<cache-path name="updates" path="updates/"/>'));
      final kt = File('android/app/src/main/kotlin/io/zakiai/workspace/UpdateInstaller.kt').readAsStringSync();
      expect(kt, contains('file.parentFile != dir'));
      expect(kt, contains('endsWith(".apk")'));
      expect(RegExp(r'[\u0600-\u06FF]').hasMatch(kt), isFalse, reason: 'no Arabic in the Android side');
    });

    test('the call\'s service is the app\'s own, of the microphone, the camera and (while the screen is shared) the capture, and writes no sentence: its words come from the app', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifest, contains('android:name=".CallService"'));
      expect(manifest, contains('android:exported="false"'));
      expect(manifest, contains('android:foregroundServiceType="microphone|camera|mediaProjection"'));
      final service = File('android/app/src/main/kotlin/io/zakiai/workspace/CallService.kt').readAsStringSync();
      final activity = File('android/app/src/main/kotlin/io/zakiai/workspace/MainActivity.kt').readAsStringSync();
      String code(String s) => s.split('\n').where((l) => !l.trimLeft().startsWith('*') && !l.trimLeft().startsWith('//') && !l.trimLeft().startsWith('/**')).join('\n');
      expect(RegExp('[\u0600-\u06FF]').hasMatch(code(service) + code(activity)), isFalse, reason: 'no Arabic sentence written by hand outside the generated words');
      expect(service, contains('"io.zakiai.workspace/call"'));
      expect(File('lib/src/calls/call_keeper.dart').readAsStringSync(), contains("MethodChannel('io.zakiai.workspace/call')"), reason: 'the two ends of the channel have the same name');
    });

    test('a ring of the closed app tells the site «this phone is ringing» with the pairing\'s own key, over https, once per ring, and writes no sentence', () {
      final ack = File('android/app/src/main/kotlin/io/zakiai/workspace/RingAck.kt').readAsStringSync();
      final notes = File('android/app/src/main/kotlin/io/zakiai/workspace/LineNotes.kt').readAsStringSync();
      expect(ack, contains('/api/device/call-ringing'));
      expect(ack, contains('Authorization'));
      expect(ack, contains('startsWith("https://")'), reason: 'the key never goes over plain http');
      expect(ack, contains('instanceFollowRedirects = false'));
      String code(String s) => s.split('\n').where((l) => !l.trimLeft().startsWith('*') && !l.trimLeft().startsWith('//') && !l.trimLeft().startsWith('/**')).join('\n');
      expect(RegExp('[\u0600-\u06FF]').hasMatch(code(ack)), isFalse);
      // said where the ring is shown, which returns early for the same call (so once per ring)
      expect(notes, contains('RingAck.callIdOf(tag, path)'));
      expect(notes.indexOf('if (tag.isNotEmpty() && tag == LineStore.ringTag(c)) return'), lessThan(notes.indexOf('RingAck.callIdOf')));
    });

    test('the ring\'s sound is the phone\'s own ringtone and the Kotlin app\'s call vibration, asked over the call\'s channel, and writes no sentence', () {
      final ring = File('android/app/src/main/kotlin/io/zakiai/workspace/Ring.kt').readAsStringSync();
      final activity = File('android/app/src/main/kotlin/io/zakiai/workspace/MainActivity.kt').readAsStringSync();
      final dart = File('lib/src/calls/call_ring.dart').readAsStringSync();
      String code(String s) => s.split('\n').where((l) => !l.trimLeft().startsWith('*') && !l.trimLeft().startsWith('//') && !l.trimLeft().startsWith('/**')).join('\n');
      expect(RegExp('[\u0600-\u06FF]').hasMatch(code(ring)), isFalse);
      expect(ring, contains('RingtoneManager.TYPE_RINGTONE'));
      expect(ring, contains('AudioAttributes.USAGE_NOTIFICATION_RINGTONE'));
      expect(ring, contains('longArrayOf(0, 700, 500, 700, 500)'), reason: 'the rhythm of the Kotlin app\'s ring channel (Notifier.java)');
      expect(ring, contains('RINGER_MODE_SILENT'), reason: 'a phone on silent stays silent');
      for (final method in <String>['ring', 'quiet']) {
        expect(activity, contains('"$method" ->'), reason: 'MainActivity answers $method');
        expect(dart, contains("invokeMethod<void>('$method'"), reason: 'the app asks $method');
      }
      expect(dart, contains("MethodChannel('io.zakiai.workspace/call')"));
      expect(activity, contains('Ring.stop()'), reason: 'the ring stops with the app\'s engine');
    });
  });
}
