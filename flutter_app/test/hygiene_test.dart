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
    test('the manifest: internet, the fingerprint and the microphone only, no backup, https only', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(RegExp(r'uses-permission android:name="([^"]+)"').allMatches(manifest).map((m) => m.group(1)), unorderedEquals(['android.permission.INTERNET', 'android.permission.USE_BIOMETRIC', 'android.permission.RECORD_AUDIO']));
      expect(manifest, contains('android:allowBackup="false"'));
      expect(manifest, contains('android:usesCleartextTraffic="false"'));
      expect(manifest, contains('@string/app_name'));
    });
  });
}
