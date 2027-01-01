import 'dart:async';

import 'package:flutter/services.dart';

/// THE LIGHT BUZZ OF A GESTURE — the site's `hapticTick` (`src/lib/chat/v2/phone/swipe-reply.ts`, 12 ms where the browser has `navigator.vibrate`): a long press that opens a menu,
/// a swipe that reaches its trigger, and (the owner's order of 2027-01-01) a reaction. The phone's own setting for touch feedback decides; a phone with no motor, and a test, are
/// simply silent. Never throws.
abstract final class Haptics {
  /// A short, light tick.
  static void tick() {
    try {
      unawaited(HapticFeedback.lightImpact().catchError((Object _) {}));
    } catch (_) {
      // no motor, no tick
    }
  }
}
