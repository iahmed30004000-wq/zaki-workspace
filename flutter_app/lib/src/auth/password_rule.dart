import '../i18n/i18n.dart';

/// The client-side check of a new password — the server's own rule (src/server/validation.ts `passwordShape`). Pure.
/// The first thing wrong with it, as the sentence the screen shows, or null when it is fine.
String? passwordProblem(String current, String next, String confirm) {
  if (next.length < 8) return tr('onboarding.err_min8');
  if (!next.runes.any((c) => (c >= 0x61 && c <= 0x7a) || (c >= 0x41 && c <= 0x5a))) return tr('onboarding.err_letter');
  if (!next.runes.any((c) => c >= 0x30 && c <= 0x39)) return tr('onboarding.err_digit');
  if (next == current) return tr('onboarding.err_same');
  if (next != confirm) return tr('onboarding.err_mismatch');
  return null;
}
