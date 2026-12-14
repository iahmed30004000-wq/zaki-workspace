import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'glass.dart' show selectionOn;
import 'palettes.g.dart';

/// The family names declared in pubspec.yaml (the same fonts as the website and the Kotlin app; credited in public/brand/CREDITS.md).
const String bodyFont = 'IBMPlexSansArabic';
const String kufiFont = 'ReemKufi';

/// A Material theme out of the site's palette: the roles keep their meaning (accent = primary button, links, selection; surfaces and greys everywhere else;
/// status colours only for status). Pure: a test pins the mapping.
/// The phone's status bar over a page of [theme], as Material's bar set it over its own colour (no page has that bar any more): transparent, its
/// clock and battery dark on a light theme and light on a dark one. A page over a picture sets its own.
SystemUiOverlayStyle statusBarOf(ZkTheme theme) => SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarBrightness: theme.dark ? Brightness.dark : Brightness.light,
      statusBarIconBrightness: theme.dark ? Brightness.light : Brightness.dark,
    );

/// The phone's status bar over a picture on the dark scrim (the picture viewer), in every theme: transparent, its icons light.
const SystemUiOverlayStyle statusBarOverPicture = SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarBrightness: Brightness.dark, statusBarIconBrightness: Brightness.light);

ThemeData materialThemeOf(ZkTheme theme) {
  final c = theme.colors;
  // what is CHOSEN (a chip, the indicator of a bar, a tonal button) is the accent at 15% with the accent on it (D1: one accent; Kotlin's PillTab) —
  // never the gold of accent-2, which Material would otherwise take for every selection; the gold stays the star's (`secondary`)
  final chosen = selectionOn(c, c.surface);
  final scheme = ColorScheme(
    brightness: theme.dark ? Brightness.dark : Brightness.light,
    primary: c.accent,
    onPrimary: c.accentFg,
    secondary: c.accent2,
    onSecondary: c.scrim,
    secondaryContainer: chosen.fill,
    onSecondaryContainer: chosen.ink,
    error: c.danger,
    onError: c.dangerFg,
    surface: c.surface,
    onSurface: c.fg,
    surfaceContainerLow: c.surface1,
    surfaceContainer: c.surface1,
    surfaceContainerHigh: c.surface2,
    surfaceContainerHighest: c.surface2,
    onSurfaceVariant: c.fgMuted,
    outline: c.border,
    outlineVariant: c.border,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: bodyFont, scaffoldBackgroundColor: c.surface, dividerColor: c.border);
  final headings = theme.kufiHeadings ? kufiFont : bodyFont;
  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      headlineLarge: base.textTheme.headlineLarge?.copyWith(fontFamily: headings),
      headlineMedium: base.textTheme.headlineMedium?.copyWith(fontFamily: headings),
      headlineSmall: base.textTheme.headlineSmall?.copyWith(fontFamily: headings),
    ),
    inputDecorationTheme: InputDecorationTheme(border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
    dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),
  );
}

/// The theme of the person: follows `Me.theme` (the site's key; «system» and an unknown key mean the default, as on the site).
class ThemeKeyController extends Notifier<String> {
  @override
  String build() => defaultThemeKey;

  void follow(String? key) {
    final next = (key == null || key == 'system') ? defaultThemeKey : themeOf(key).key;
    if (next != state) state = next;
  }
}

final themeKeyProvider = NotifierProvider<ThemeKeyController, String>(ThemeKeyController.new);

/// The site's colour tokens of the person's theme, for a widget: `ref.zk.bubbleOut`, `ref.zk.danger` ... Never a hex value in a screen.
extension ZkColorsOfRef on WidgetRef {
  ZkColors get zk => themeOf(watch(themeKeyProvider)).colors;

  /// The whole theme: its colours, the light its glass catches and its card shadow (lib/src/theme/glass.dart).
  ZkTheme get zkTheme => themeOf(watch(themeKeyProvider));
}
