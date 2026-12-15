import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'auth/session.dart';
import 'i18n/i18n.dart';
import 'lock/lock_gate.dart';
import 'providers.dart';
import 'shell/router.dart';
import 'theme/palettes.g.dart';
import 'theme/zk_theme.dart';

/// Lists move under a finger on the phone; on a computer the person also drags with the mouse and the trackpad (Flutter leaves the mouse out by default),
/// so every screen of the phone's app works the same way there.
class ZakiScrollBehavior extends MaterialScrollBehavior {
  const ZakiScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => <PointerDeviceKind>{...super.dragDevices, PointerDeviceKind.mouse, PointerDeviceKind.trackpad, PointerDeviceKind.stylus};
}

/// The app: Arabic, right to left, in the person's theme, behind the lock.
class ZakiApp extends ConsumerWidget {
  const ZakiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // the person's own theme follows them to this phone
    ref.listen<SessionState>(sessionProvider, (previous, next) => ref.read(themeKeyProvider.notifier).follow(next.me?.theme));
    final config = ref.watch(appConfigProvider);
    final zk = themeOf(ref.watch(themeKeyProvider));
    final theme = materialThemeOf(zk);
    return MaterialApp.router(
      title: config.isNext ? tr('appshell.next_label') : tr('appshell.name'),
      debugShowCheckedModeBanner: false,
      theme: theme,
      locale: const Locale('ar'),
      supportedLocales: const <Locale>[Locale('ar')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: ref.watch(routerProvider),
      scrollBehavior: const ZakiScrollBehavior(),
      // the status bar's icons follow the theme (`statusBarOf`): Material's bar set them, and no page has it any more
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: statusBarOf(zk),
        child: Directionality(textDirection: TextDirection.rtl, child: LockGate(child: child ?? const SizedBox.shrink())),
      ),
    );
  }
}
