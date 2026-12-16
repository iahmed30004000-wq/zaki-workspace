
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'auth/session.dart';
import 'desktop/desktop_shell.dart';
import 'desktop/layout/columns.dart';
import 'desktop/layout/pane.dart';

export 'desktop/layout/pane.dart' show desktopFrameProvider;
import 'desktop/title_bar.dart';
import 'desktop/tray_unread.dart';
import 'desktop/window_controls.dart';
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

/// The Windows app is the phone's app: on a wide window the screens stay the width of a phone, in the middle, on the theme's own ground, instead of
/// stretching (every screen was drawn for a phone). The phone has no frame. Tests (the Linux host) see the phone unless they override this.

/// How wide the phone's screens are allowed to be inside the Windows window.
const double desktopFrameWidth = 520;

/// Holds [child] to a phone's width, centred, and tells everything below the width it really has (`MediaQuery`), so no screen measures the window.
class DesktopFrame extends StatelessWidget {
  const DesktopFrame({super.key, required this.ground, required this.child});
  final Color ground;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    if (mq.size.width <= desktopFrameWidth) return child;
    return ColoredBox(
      color: ground,
      child: Center(
        child: SizedBox(
          width: desktopFrameWidth,
          child: MediaQuery(data: mq.copyWith(size: Size(desktopFrameWidth, mq.size.height)), child: child),
        ),
      ),
    );
  }
}

/// The app: Arabic, right to left, in the person's theme, behind the lock.
class ZakiApp extends ConsumerWidget {
  const ZakiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // the person's own theme follows them to this phone
    ref.listen<SessionState>(sessionProvider, (previous, next) => ref.read(themeKeyProvider.notifier).follow(next.me?.theme));
    // the icon by the clock says how many chats wait (only the Windows program has one)
    ref.listen<int>(trayUnreadProvider, (previous, n) => ref.read(desktopShellProvider).setUnread(n));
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
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: _withTitleBar(
            context,
            ref.watch(ownTitleBarProvider),
            // wide enough for the three columns, the shell lays them out itself (`DesktopLayout`); the frame is only for the windows between a phone and that
            ref.watch(desktopFrameProvider) && MediaQuery.sizeOf(context).width < Cols.singleBelow
                ? DesktopFrame(ground: zk.colors.surface1, child: LockGate(child: child ?? const SizedBox.shrink()))
                : LockGate(child: child ?? const SizedBox.shrink()),
          ),
        ),
      ),
    );
  }
}

/// The Windows program's own title bar on top, and everything under it told the height it really has.
Widget _withTitleBar(BuildContext context, bool own, Widget body) {
  if (!own) return body;
  final mq = MediaQuery.of(context);
  return Column(
    children: <Widget>[
      const DesktopTitleBar(),
      Expanded(child: MediaQuery(data: mq.copyWith(size: Size(mq.size.width, mq.size.height - titleBarHeight)), child: body)),
    ],
  );
}
