import 'package:cupertino_ui/cupertino_ui.dart';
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

/// The app: Arabic, right to left, in the person's theme, behind the lock.
class ZakiApp extends ConsumerWidget {
  const ZakiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // the person's own theme follows them to this phone
    ref.listen<SessionState>(sessionProvider, (previous, next) => ref.read(themeKeyProvider.notifier).follow(next.me?.theme));
    final config = ref.watch(appConfigProvider);
    final theme = materialThemeOf(themeOf(ref.watch(themeKeyProvider)));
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
      builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: LockGate(child: child ?? const SizedBox.shrink())),
    );
  }
}
