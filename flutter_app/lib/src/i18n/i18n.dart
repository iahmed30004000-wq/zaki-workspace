import 'strings.g.dart';

/// The Arabic sentence of a key (the site's own dictionary, generated into `strings.g.dart`), with `{name}` placeholders filled from [vars].
/// An unknown key reads as the key itself, so a missing word is visible instead of blank (a test fails on any `tr('…')` literal that is not in the dictionary).
String tr(String key, [Map<String, Object?> vars = const <String, Object?>{}]) {
  var text = zkStrings[key] ?? key;
  vars.forEach((name, value) => text = text.replaceAll('{$name}', '$value'));
  return text;
}

bool hasWord(String key) => zkStrings.containsKey(key);

/// The Arabic number form of [n]: one, two, 3-10 (few), 11+ (many). Same rule as the site's `arabicPlural`.
String pluralForm(int n) {
  if (n == 1) return 'one';
  if (n == 2) return 'two';
  final m = n % 100;
  return m >= 3 && m <= 10 ? 'few' : 'many';
}

/// `tr('<base>.<form>')` for the count: «رسالة وحدة» / «رسالتين» / «٣ رسائل» / «١١ رسالة»; `{n}` is filled with the count.
String trPlural(String base, int n, [Map<String, Object?> vars = const <String, Object?>{}]) => tr('$base.${pluralForm(n)}', <String, Object?>{'n': n, ...vars});
