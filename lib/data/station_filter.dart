import '../models/station.dart';
import 'names.dart';

/// The properties stations can be filtered and arranged by.
enum Field {
  country,
  city,
  language,
  category;

  String of(Station s) => switch (this) {
    country => s.country,
    city => s.city,
    language => s.language,
    category => s.category,
  };
}

typedef Label = String Function(Field field, String value);

class StationFilter {
  const StationFilter({this.query = '', this.chosen = const {}, this.arrangeBy = Field.country});

  final String query;

  /// An empty value selects stations where the property is unknown.
  final Map<Field, String> chosen;

  /// Null arranges by name alone.
  final Field? arrangeBy;

  StationFilter withQuery(String q) => StationFilter(query: q, chosen: chosen, arrangeBy: arrangeBy);
  StationFilter arranged(Field? by) => StationFilter(query: query, chosen: chosen, arrangeBy: by);
  StationFilter cleared() => StationFilter(query: query, arrangeBy: arrangeBy);

  StationFilter choose(Field field, String? value) {
    final next = {...chosen}..remove(field);
    if (value != null) next[field] = value;
    // A city left over from another country would always give an empty list.
    if (field == Field.country) next.remove(Field.city);
    return StationFilter(query: query, chosen: next, arrangeBy: arrangeBy);
  }

  List<Station> apply(List<Station> all) {
    final q = normalize(query);
    return [
      for (final s in all)
        if (_matches(s) && (q.isEmpty || normalize('${s.name} ${s.latin}').contains(q))) s,
    ];
  }

  /// Values worth offering for [field], given what the other filters already leave.
  List<String> options(Field field, List<Station> all, Label label) {
    final values = {
      for (final s in all)
        if (_matches(s, except: field)) field.of(s),
    };
    return values.toList()..sort((a, b) => _compare(field, a, b, label));
  }

  /// Sections with their stations; the only key is null when arranged by name.
  Map<String?, List<Station>> arrange(List<Station> stations, Label label) {
    final field = arrangeBy;
    if (field == null) {
      return {null: [...stations]..sort((a, b) => normalize(a.name).compareTo(normalize(b.name)))};
    }
    final groups = <String, List<Station>>{};
    for (final s in stations) {
      (groups[field.of(s)] ??= []).add(s);
    }
    final keys = groups.keys.toList()..sort((a, b) => _compare(field, a, b, label));
    return {for (final k in keys) k: groups[k]!};
  }

  bool _matches(Station s, {Field? except}) =>
      chosen.entries.every((e) => e.key == except || e.key.of(s) == e.value);

  static int _compare(Field field, String a, String b, Label label) {
    if (a.isEmpty != b.isEmpty) return a.isEmpty ? 1 : -1;
    return normalize(label(field, a)).compareTo(normalize(label(field, b)));
  }
}
