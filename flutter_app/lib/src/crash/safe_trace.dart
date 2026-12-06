/// What of an error may leave the phone: its class and its code frames, never its MESSAGE. A message can carry what the person typed or what the server
/// answered, and the house rule is that no such thing reaches a log. Pure.
class SafeTrace {
  static const int maxFrames = 40;

  /// `FormatException [main]`: the class of the error, and where it happened if known.
  static String headline(Object error, {String? where}) => where == null ? error.runtimeType.toString() : '${error.runtimeType} [$where]';

  /// The first [maxFrames] frames of a stack, one per line, as written by the runtime (they hold file names and line numbers, never values).
  static String stack(StackTrace? trace, {int frames = maxFrames}) {
    if (trace == null) return '';
    final lines = trace.toString().split('\n').where((l) => l.trim().isNotEmpty).toList();
    return lines.take(frames).join('\n');
  }
}
