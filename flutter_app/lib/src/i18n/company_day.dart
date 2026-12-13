import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

bool _ready = false;

String _two(int n) => n < 10 ? '0$n' : '$n';

/// The day («YYYY-MM-DD») an instant belongs to in the COMPANY's time zone (an IANA name such as `Asia/Amman`), as the site cuts it (`dayOfInstant` of src/lib/due-day.ts):
/// the phone's own zone never decides what «اليوم» is, so the phone and the site cannot disagree. A zone name this phone does not know falls back to the phone's own zone.
String dayInCompanyZone(DateTime instant, String? zone) {
  DateTime parts = instant.toLocal();
  if (zone != null && zone.isNotEmpty) {
    if (!_ready) {
      tzdata.initializeTimeZones();
      _ready = true;
    }
    try {
      final t = tz.TZDateTime.from(instant.toUtc(), tz.getLocation(zone));
      parts = DateTime(t.year, t.month, t.day);
    } on tz.LocationNotFoundException {
      parts = instant.toLocal();
    }
  }
  return '${parts.year.toString().padLeft(4, '0')}-${_two(parts.month)}-${_two(parts.day)}';
}
