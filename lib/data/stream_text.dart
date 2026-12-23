import '../models/station.dart';
import 'names.dart';
import 'station_importer.dart';

/// What a radio stream says it is playing, ready to show. Null when it says nothing useful.
///
/// Streams rarely name their encoding: text that is not UTF-8 arrives as Latin-1, which turns
/// Arabic and Turkish letters into accented ones, so the station's language decides how to read it.
String? streamText(String? raw, Station station) {
  if (raw == null) return null;
  final text = _repair(raw, station).replaceAll(RegExp(r'\s+'), ' ').replaceAll(RegExp(r'^[\s\-–|]+|[\s\-–|]+$'), '');
  final plain = normalize(text);
  if (!RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(text)) return null;
  if (const {'unknown', 'n/a', 'no title', 'untitled', 'unknown - unknown'}.contains(plain)) return null;
  if (RegExp(r'^(https?://|www\.)\S+$', caseSensitive: false).hasMatch(text)) return null;
  if (plain == normalize(station.name) || plain == normalize(station.latin)) return null;
  return text;
}

String _repair(String text, Station s) {
  final units = text.codeUnits;
  if (units.every((c) => c < 0x80) || units.any((c) => c > 0xFF)) return text;
  if (const {'ar', 'fa'}.contains(s.language) || const {'IQ', 'IR'}.contains(s.country)) {
    return StationImporter.fromWindows1256(units);
  }
  if (s.country == 'TR' || s.language == 'tr') {
    const turkish = {'Ð': 'Ğ', 'ð': 'ğ', 'Ý': 'İ', 'ý': 'ı', 'Þ': 'Ş', 'þ': 'ş'};
    return text.replaceAllMapped(RegExp('[ÐðÝýÞþ]'), (m) => turkish[m[0]]!);
  }
  return text;
}
