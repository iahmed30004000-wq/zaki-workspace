// «الفلتر القوي»: one filter for every list — a search text, states, people, a space (or the list's own grouping) and a date range — kept as plain data and applied by one pure function, so every list filters the same way.

class FilterOption {
  const FilterOption(this.id, this.label);
  final String id;
  final String label;
}

class ListFilter {
  const ListFilter({this.query = '', this.states = const <String>{}, this.people = const <String>{}, this.spaces = const <String>{}, this.preset, this.from, this.to});

  final String query;
  final Set<String> states;
  final Set<String> people;
  final Set<String> spaces;

  /// A date range that moves with the clock («today», «week», «month»): kept as its name, so a filter saved yesterday still means «the last 7 days» today.
  final String? preset;

  /// Or a fixed range: first and last DAY (inclusive, the phone's calendar) an item's date may fall on.
  final DateTime? from;
  final DateTime? to;

  /// The range in force on [now]: the preset's, else the fixed one (either end may be open).
  (DateTime?, DateTime?) range(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    return switch (preset) {
      'today' => (today, today),
      'week' => (today.subtract(const Duration(days: 6)), today),
      'month' => (today.subtract(const Duration(days: 29)), today),
      _ => (from, to),
    };
  }

  bool get hasDates => preset != null || from != null || to != null;

  /// Anything set at all (the search text counts).
  bool get active => query.trim().isNotEmpty || hidesMore;

  /// Something other than the search text is set: items are hidden by a choice the person may have forgotten.
  bool get hidesMore => states.isNotEmpty || people.isNotEmpty || spaces.isNotEmpty || hasDates;

  /// How many choices besides the search text.
  int get count => (states.isEmpty ? 0 : 1) + (people.isEmpty ? 0 : 1) + (spaces.isEmpty ? 0 : 1) + (hasDates ? 1 : 0);

  ListFilter copyWith({String? query, Set<String>? states, Set<String>? people, Set<String>? spaces}) => ListFilter(query: query ?? this.query, states: states ?? this.states, people: people ?? this.people, spaces: spaces ?? this.spaces, preset: preset, from: from, to: to);

  /// The same filter with its dates replaced: a [preset], or a fixed [from]..[to], or none of them.
  ListFilter withDates({String? preset, DateTime? from, DateTime? to}) => ListFilter(query: query, states: states, people: people, spaces: spaces, preset: preset, from: from, to: to);

  Map<String, Object?> toJson() => <String, Object?>{
        'query': query,
        'states': states.toList(),
        'people': people.toList(),
        'spaces': spaces.toList(),
        'preset': preset,
        'from': from == null ? null : _day(from!),
        'to': to == null ? null : _day(to!),
      };

  static ListFilter fromJson(Object? raw) {
    if (raw is! Map) return const ListFilter();
    Set<String> set(Object? v) => v is List ? <String>{for (final e in v) if (e is String) e} : const <String>{};
    DateTime? day(Object? v) => v is String ? DateTime.tryParse(v) : null;
    return ListFilter(query: raw['query'] is String ? raw['query'] as String : '', states: set(raw['states']), people: set(raw['people']), spaces: set(raw['spaces']), preset: raw['preset'] is String ? raw['preset'] as String : null, from: day(raw['from']), to: day(raw['to']));
  }

  static String _day(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

/// How one kind of list answers the filter's questions about an item.
class FilterSpec<T> {
  const FilterSpec({required this.key, required this.text, this.stateOptions = const <FilterOption>[], this.states, this.people, this.space, this.date, this.stateLabelKey = 'filter.state', this.peopleLabelKey = 'filter.person', this.spaceLabelKey = 'filter.space'});

  /// The list's name: the filter is kept under it between openings.
  final String key;
  final String Function(T item) text;
  final List<FilterOption> stateOptions;
  final Set<String> Function(T item)? states;
  final List<FilterOption> Function(T item)? people;
  final FilterOption? Function(T item)? space;
  final DateTime? Function(T item)? date;
  final String stateLabelKey;
  final String peopleLabelKey;
  final String spaceLabelKey;
}

/// Arabic search folding: no diacritics or tatweel, one alef, one ya, one ha, lower case.
String foldText(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    if ((r >= 0x064B && r <= 0x0652) || r == 0x0670 || r == 0x0640) continue;
    switch (r) {
      case 0x0623 || 0x0625 || 0x0622:
        b.writeCharCode(0x0627);
      case 0x0649:
        b.writeCharCode(0x064A);
      case 0x0629:
        b.writeCharCode(0x0647);
      default:
        b.write(String.fromCharCode(r).toLowerCase());
    }
  }
  return b.toString();
}

DateTime _startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);

List<T> applyFilter<T>(List<T> items, ListFilter f, FilterSpec<T> spec, {DateTime? now}) {
  if (!f.active) return items;
  final words = foldText(f.query).split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList(growable: false);
  final (rawFrom, rawTo) = f.range(now ?? DateTime.now());
  final from = rawFrom == null ? null : _startOfDay(rawFrom);
  final to = rawTo == null ? null : _startOfDay(rawTo).add(const Duration(days: 1));
  return <T>[
    for (final item in items)
      if (_matches(item, f, spec, words, from, to)) item,
  ];
}

bool _matches<T>(T item, ListFilter f, FilterSpec<T> spec, List<String> words, DateTime? from, DateTime? to) {
  if (words.isNotEmpty) {
    final text = foldText(spec.text(item));
    if (!words.every(text.contains)) return false;
  }
  if (f.states.isNotEmpty) {
    final mine = spec.states?.call(item) ?? const <String>{};
    if (!f.states.any(mine.contains)) return false;
  }
  if (f.people.isNotEmpty) {
    final mine = <String>{for (final o in spec.people?.call(item) ?? const <FilterOption>[]) o.id};
    if (!f.people.any(mine.contains)) return false;
  }
  if (f.spaces.isNotEmpty) {
    final s = spec.space?.call(item);
    if (s == null || !f.spaces.contains(s.id)) return false;
  }
  if (from != null || to != null) {
    final d = spec.date?.call(item)?.toLocal();
    if (d == null) return false;
    if (from != null && d.isBefore(from)) return false;
    if (to != null && !d.isBefore(to)) return false;
  }
  return true;
}

/// The people (or spaces) that appear in [items], each once, in the order first met: what the sheet offers to pick from.
List<FilterOption> peopleIn<T>(List<T> items, FilterSpec<T> spec) {
  final seen = <String>{};
  return <FilterOption>[
    for (final item in items)
      for (final o in spec.people?.call(item) ?? const <FilterOption>[])
        if (seen.add(o.id)) o,
  ];
}

List<FilterOption> spacesIn<T>(List<T> items, FilterSpec<T> spec) {
  final seen = <String>{};
  return <FilterOption>[
    for (final item in items)
      if (spec.space?.call(item) case final o? when seen.add(o.id)) o,
  ];
}
