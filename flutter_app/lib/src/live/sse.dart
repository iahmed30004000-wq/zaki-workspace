/// One frame of the site's live stream: `id:` (stored events only), `event:` (ping · reload · bye; absent for an event) and `data:`.
class SseFrame {
  const SseFrame(this.id, this.event, this.data);
  final String? id;
  final String? event;
  final String data;
}

/// Reads the stream line by line (the text/event-stream format: fields until an empty line, `:` starts a comment). Pure: the line only feeds it
/// lines. The Kotlin app's `SseParser`.
class SseParser {
  String? _id;
  String? _event;
  final StringBuffer _data = StringBuffer();
  bool _hasData = false;

  /// Feeds one line (without its line break); returns the frame an empty line completes, or null.
  SseFrame? line(String raw) {
    if (raw.isEmpty) {
      if (!_hasData && _event == null) {
        _id = null;
        return null;
      }
      final frame = SseFrame(_id, _event, _data.toString());
      _id = null;
      _event = null;
      _data.clear();
      _hasData = false;
      return frame;
    }
    if (raw.startsWith(':')) return null;
    final colon = raw.indexOf(':');
    final field = colon < 0 ? raw : raw.substring(0, colon);
    var value = colon < 0 ? '' : raw.substring(colon + 1);
    if (value.startsWith(' ')) value = value.substring(1);
    switch (field) {
      case 'id':
        _id = value;
      case 'event':
        _event = value;
      case 'data':
        if (_hasData) _data.write('\n');
        _data.write(value);
        _hasData = true;
    }
    return null;
  }
}
