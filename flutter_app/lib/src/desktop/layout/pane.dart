import 'dart:io' show Platform;

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// True for everything drawn inside the conversation PANE of the Windows program's three-column layout (`DesktopLayout`): the places there drop their own
/// chrome (the bar at the bottom, the site's top bar) and the chat list's route shows an empty pane, because the list is the column beside it. False
/// everywhere else, the phone included.
final inPaneProvider = Provider<bool>((ref) => false);

/// True when the window is ONE column (the list and the chat take turns): the chat's arrow then carries the unread count, as in Telegram's narrow window.
final paneSingleProvider = Provider<bool>((ref) => false);

/// The Windows program (a window the person can widen): true on Windows only. A test (on the Linux host) overrides it to see the program's layout.
final desktopFrameProvider = Provider<bool>((ref) => Platform.isWindows);
