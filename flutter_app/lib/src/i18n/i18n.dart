import 'strings.g.dart';

/// The Arabic sentence of a key (the site's own dictionary, generated into `strings.g.dart`), with `{name}` placeholders filled from [vars].
/// An unknown key reads as the key itself, so a missing word is visible instead of blank (a test fails on any `tr('…')` literal that is not in the dictionary).
String tr(String key, [Map<String, Object?> vars = const <String, Object?>{}]) {
  var text = zkStrings[key] ?? key;
  vars.forEach((name, value) => text = text.replaceAll('{$name}', '$value'));
  return text;
}

bool hasWord(String key) => zkStrings.containsKey(key);
