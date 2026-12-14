import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'glass.dart' show selectionOn;
import 'palettes.g.dart';

/// The family names declared in pubspec.yaml (the same fonts as the website and the Kotlin app; credited in public/brand/CREDITS.md).
const String bodyFont = 'IBMPlexSansArabic';
const String kufiFont = 'ReemKufi';

/// The phone's status bar over a page of [theme], as Material's bar set it over its own colour (no page has that bar any more): transparent, its
/// clock and battery dark on a light theme and light on a dark one. A page over a picture sets its own.
SystemUiOverlayStyle statusBarOf(ZkTheme theme) => SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarBrightness: theme.dark ? Brightness.dark : Brightness.light,
      statusBarIconBrightness: theme.dark ? Brightness.light : Brightness.dark,
    );

/// The phone's status bar over a picture on the dark scrim (the picture viewer), in every theme: transparent, its icons light.
const SystemUiOverlayStyle statusBarOverPicture = SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarBrightness: Brightness.dark, statusBarIconBrightness: Brightness.light);

/// A Material theme out of the site's palette: the roles keep their meaning (accent = primary button, links, selection; surfaces and greys everywhere else;
/// status colours only for status). Pure: a test pins the mapping.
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
  final toastColours = toastOf(theme);
  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      headlineLarge: base.textTheme.headlineLarge?.copyWith(fontFamily: headings),
      headlineMedium: base.textTheme.headlineMedium?.copyWith(fontFamily: headings),
      headlineSmall: base.textTheme.headlineSmall?.copyWith(fontFamily: headings),
    ),
    inputDecorationTheme: InputDecorationTheme(border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
    dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),
    // The floating things that are not glass, as the site draws them (step 7g): a dialog stands over the scrim and a menu or a toast is there for a
    // moment; their words are what is read, so they are solid, with D1's one soft shadow. A dialog (`src/components/ui/dialog.tsx`): surface-1
    // over the scrim at 60%, 12 round, the whole width but 16 on each side up to the site's 448; its edge is the site's muted ring, since the border alone is under 2:1
    // against surface-1 and the dimmed page would swallow it. The title is an h2 of the site (the headings face), the words fg-muted.
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface1,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shadowColor: c.scrim,
      barrierColor: c.scrim.withValues(alpha: dialogScrim),
      insetPadding: const EdgeInsets.all(16),
      // tight at 448, so the insets bring it to the phone's width but 32 (Material's own is as narrow as its words, down to 280)
      constraints: const BoxConstraints.tightFor(width: dialogWidth),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: c.muted)),
      // the site's h1-h3 add 0.18em between words (`globals.css`), as the door's title does: Reem Kufi's own space runs a title's words together
      titleTextStyle: TextStyle(fontFamily: headings, fontSize: 16, height: 1.5, fontWeight: FontWeight.w600, wordSpacing: 16 * 0.18, color: c.fg),
      contentTextStyle: TextStyle(fontFamily: bodyFont, fontSize: 14, height: 24 / 14, color: c.fgMuted),
    ),
    // A bottom sheet (`sheet.tsx` on a phone): solid surface-1 over the scrim at 60%, 16 round on top (rounded-t-2xl) with the muted ring, one soft shadow.
    // Its words are what is read, so it is solid as the dialog is (step 7j); the grip is the muted ink.
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surface1,
      modalBackgroundColor: c.surface1,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      modalElevation: 6,
      shadowColor: c.scrim,
      modalBarrierColor: c.scrim.withValues(alpha: dialogScrim),
      shape: RoundedRectangleBorder(borderRadius: const BorderRadius.vertical(top: Radius.circular(16)), side: BorderSide(color: c.muted)),
      dragHandleColor: c.muted,
      clipBehavior: Clip.antiAlias,
    ),
    // A menu (`dropdown-menu.tsx`): surface-1, 12 round with the border, 4 around its lines, and it opens under its button as the site's does
    // (Material's opens over the button that opened it). A line is the site's `text-sm`: 14 on a line of 20 at the body's weight, at half strength
    // when it cannot be chosen. Material 3 draws a line in `labelTextStyle` only (its own is 14 medium, spaced out); `textStyle` is never read.
    popupMenuTheme: PopupMenuThemeData(
      position: PopupMenuPosition.under,
      color: c.surface1,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shadowColor: c.scrim,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: c.border)),
      menuPadding: const EdgeInsets.all(4),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(fontFamily: bodyFont, fontSize: 14, height: 20 / 14, fontWeight: FontWeight.w400, color: states.contains(WidgetState.disabled) ? c.fg.withValues(alpha: 0.5) : c.fg),
      ),
    ),
    // the toast (`toast.tsx`): a pill 16 round floating 16 from the sides, in [toastOf]'s colours; an action is its own words, as the site's
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: toastColours.fill,
      contentTextStyle: TextStyle(fontFamily: bodyFont, fontSize: 14, height: 1.5, color: toastColours.ink),
      actionTextColor: toastColours.ink,
      // a close «×» is the toast's own ink too (Material's is the page's surface: 1.2:1 on a dark theme's pill)
      closeIconColor: toastColours.ink,
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.fromLTRB(16, 5, 16, 10),
    ),
  );
}

/// How dark the page goes behind a dialog: the site's `bg-scrim/60`.
const double dialogScrim = 0.6;

/// The widest a dialog gets: the site's default `max-w-md`. On a phone the dialog is the whole width but 16 on each side.
const double dialogWidth = 448;

/// The `builder:` of every `showDatePicker` and `showDateRangePicker` of the app. Material's pickers are dialogs of their own size (a day 360
/// wide standing and 496 lying down, a range the whole screen), which [dialogWidth] must not reach: this gives them back Material's own rule (at
/// least 280, as wide as the picker asks) and keeps the rest of the theme (`test/floating_test.dart` holds every picker to it).
Widget keepPickerSize(BuildContext context, Widget? child) {
  final theme = Theme.of(context);
  return Theme(data: theme.copyWith(dialogTheme: theme.dialogTheme.copyWith(constraints: const BoxConstraints(minWidth: 280))), child: child!);
}

/// The height a toast of [lines] lines takes in the floating place at the person's text size: the theme's margin around it (5 above, 10 below),
/// Material's 14 above and below its words, and its lines in the theme's style (14 on a line of 1.5). `test/toast_room_test.dart` holds it to
/// what Material draws.
double toastRoom(ThemeData theme, TextScaler scaler, {int lines = 1}) {
  final toast = theme.snackBarTheme;
  final style = toast.contentTextStyle!;
  return toast.insetPadding!.vertical + 2 * 14 + lines * scaler.scale(style.fontSize!) * style.height!;
}

/// The toast's colours, the site's on a phone: on a light theme the text colour with the page's surface on it, on a dark one surface-2 with the
/// text colour (4.5:1 or more in all eight themes, `test/floating_test.dart`; 11.6:1 at the lowest today). Pure.
({Color fill, Color ink}) toastOf(ZkTheme theme) {
  final c = theme.colors;
  return theme.dark ? (fill: c.surface2, ink: c.fg) : (fill: c.fg, ink: c.surface);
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
