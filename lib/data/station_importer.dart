import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import '../models/station.dart';
import 'names.dart';

/// Why a file could not be imported; the interface words it for the user.
enum ImportProblem { empty, unknownFormat, oldExcel, brokenExcel, tooLarge }

class ImportException implements Exception {
  const ImportException(this.problem);
  final ImportProblem problem;
}

const maxImportBytes = 30 * 1024 * 1024;

/// Reads stations from an IPTV playlist (M3U), an Excel workbook (xlsx) or a CSV file.
class StationImporter {
  const StationImporter(this.names);
  final Names names;

  static String idFor(String url) => 'custom:$url';
  static String _logo(String text) => isUrl(text) ? text : '';
  static bool isUrl(String s) => RegExp(r'^https?://\S+$', caseSensitive: false).hasMatch(s);

  /// [forced] overrides the TV/radio guess for every entry.
  List<Station> parse(Uint8List bytes, {Kind? forced}) {
    if (bytes.length > maxImportBytes) throw const ImportException(ImportProblem.tooLarge);
    final List<Station> found;
    if (_startsWith(bytes, const [0x50, 0x4B])) {
      found = _readSheets(_xlsxSheets(bytes), forced);
    } else if (_startsWith(bytes, const [0xD0, 0xCF])) {
      throw const ImportException(ImportProblem.oldExcel);
    } else {
      final text = _decode(bytes);
      found = text.toUpperCase().contains('#EXTINF') ? _readM3u(text, forced) : _readSheets([csvRows(text)], forced);
    }
    if (found.isEmpty) throw const ImportException(ImportProblem.empty);
    final seen = <String>{};
    return found.where((s) => seen.add(s.id)).toList();
  }

  // --- M3U ---

  static final _attribute = RegExp(r'([\w-]+)="([^"]*)"');

  List<Station> _readM3u(String text, Kind? forced) {
    final out = <Station>[];
    String? info;
    var group = '';
    var headers = <String, String>{};
    for (final raw in const LineSplitter().convert(text)) {
      final line = raw.trim();
      final upper = line.toUpperCase();
      if (upper.startsWith('#EXTINF')) {
        info = line;
        group = '';
        headers = {};
      } else if (upper.startsWith('#EXTGRP:')) {
        group = line.substring(8).trim();
      } else if (upper.startsWith('#EXTVLCOPT:')) {
        final eq = line.indexOf('=');
        final header = switch (eq < 0 ? '' : line.substring(11, eq).trim().toLowerCase()) {
          'http-user-agent' => 'User-Agent',
          'http-referrer' || 'http-referer' => 'Referer',
          _ => null,
        };
        if (header != null) headers[header] = line.substring(eq + 1).trim();
      } else if (info != null && isUrl(line)) {
        out.add(_m3uStation(info, group, headers, line, forced));
        info = null;
      }
    }
    return out;
  }

  Station _m3uStation(String info, String extGroup, Map<String, String> headers, String url, Kind? forced) {
    final matches = _attribute.allMatches(info).toList();
    final attrs = {for (final m in matches) m[1]!.toLowerCase(): m[2]!.trim()};
    String attr(String key) => attrs[key] ?? '';
    // The name follows the first comma after the attributes; attribute values may hold commas too.
    final rest = info.substring(matches.isEmpty ? 0 : matches.last.end);
    final comma = rest.indexOf(',');
    var name = comma < 0 ? '' : rest.substring(comma + 1).trim();
    if (name.isEmpty) name = attr('tvg-name');
    final group = attr('group-title').isEmpty ? extGroup : attr('group-title');
    // Lists such as iptv-org's carry the country only in ids like "AlIraqia.iq@SD".
    final idCountry = RegExp(r'\.([a-z]{2})(@|$)', caseSensitive: false).firstMatch(attr('tvg-id'))?[1] ?? '';
    return Station(
      id: idFor(url),
      name: name.isEmpty ? url : name,
      kind: forced ?? _guessKind(url, group, radioFlag: attr('radio')),
      urls: [url],
      country: names.parseCountry(attr('tvg-country').isEmpty ? idCountry : attr('tvg-country')),
      city: names.parseCity(attr('tvg-city')),
      language: names.parseLanguage(attr('tvg-language')),
      category: Names.parseCategory(group),
      logo: _logo(attr('tvg-logo')),
      headers: headers,
    );
  }

  // --- Tables ---

  static const _titles = {
    'name': ['name', 'station', 'channel', 'title', 'الاسم', 'اسم المحطه', 'المحطه', 'القناه', 'اسم القناه', 'ad', 'adi', 'isim', 'nav', 'ناو'],
    'url': ['url', 'link', 'stream', 'stream url', 'الرابط', 'رابط', 'رابط البث', 'baglanti', 'bağlanti', 'girêdan', 'بەستەر'],
    'kind': ['type', 'kind', 'النوع', 'نوع', 'tür', 'cure', 'جۆر'],
    'country': ['country', 'الدوله', 'دوله', 'البلد', 'ülke', 'welat', 'وڵات'],
    'city': ['city', 'state', 'المدينه', 'مدينه', 'şehir', 'bajar', 'شار'],
    'language': ['language', 'اللغه', 'لغه', 'dil', 'ziman', 'زمان'],
    'logo': ['logo', 'logo url', 'الشعار', 'شعار', 'رابط الشعار', 'لۆگۆ'],
    'category': ['category', 'group', 'genre', 'التصنيف', 'تصنيف', 'الفئه', 'kategori', 'پۆل'],
  };

  static int _column(List<String> row, String key) {
    final titles = _titles[key]!.map(normalize).toSet();
    return row.indexWhere((cell) => titles.contains(normalize(cell)));
  }

  List<Station> _readSheets(List<List<List<String>>> sheets, Kind? forced) {
    final out = <Station>[];
    var sawHeader = false;
    for (final rows in sheets) {
      final headerAt = rows.indexWhere((r) => _column(r, 'name') >= 0 && _column(r, 'url') >= 0);
      if (headerAt < 0) continue;
      sawHeader = true;
      final at = {for (final key in _titles.keys) key: _column(rows[headerAt], key)};
      for (final row in rows.skip(headerAt + 1)) {
        String cell(String key) => at[key]! >= 0 && at[key]! < row.length ? row[at[key]!].trim() : '';
        final urls = cell('url').split(RegExp(r'\s+')).where(isUrl).toList();
        if (urls.isEmpty) continue;
        out.add(Station(
          id: idFor(urls.first),
          name: cell('name').isEmpty ? urls.first : cell('name'),
          kind: forced ?? _kindFromText(cell('kind')) ?? _guessKind(urls.first, cell('category')),
          urls: urls,
          country: names.parseCountry(cell('country')),
          city: names.parseCity(cell('city')),
          language: names.parseLanguage(cell('language')),
          category: Names.parseCategory(cell('category')),
          logo: _logo(cell('logo')),
        ));
      }
    }
    if (!sawHeader) throw const ImportException(ImportProblem.unknownFormat);
    return out;
  }

  static List<List<String>> csvRows(String text) {
    final firstLine = text.split('\n').first;
    int count(String s) => s.allMatches(firstLine).length;
    final separator = [',', ';', '\t'].reduce((a, b) => count(b) > count(a) ? b : a);
    final rows = <List<String>>[];
    var row = <String>[];
    final cell = StringBuffer();
    var quoted = false;
    void endCell() {
      row.add(cell.toString());
      cell.clear();
    }

    for (var i = 0; i < text.length; i++) {
      final c = text[i];
      if (quoted && c == '"' && i + 1 < text.length && text[i + 1] == '"') {
        cell.write('"');
        i++;
      } else if (c == '"') {
        quoted = !quoted;
      } else if (quoted) {
        cell.write(c);
      } else if (c == separator) {
        endCell();
      } else if (c == '\n') {
        endCell();
        rows.add(row);
        row = [];
      } else if (c != '\r') {
        cell.write(c);
      }
    }
    if (cell.isNotEmpty || row.isNotEmpty) {
      endCell();
      rows.add(row);
    }
    return rows;
  }

  /// An xlsx file is a zip of XML parts: a shared text table plus one part per sheet.
  static List<List<List<String>>> _xlsxSheets(Uint8List bytes) {
    try {
      final zip = ZipDecoder().decodeBytes(bytes);
      XmlDocument part(ArchiveFile f) {
        if (f.size > maxImportBytes * 4) throw const ImportException(ImportProblem.tooLarge);
        return XmlDocument.parse(utf8.decode(f.readBytes()!));
      }

      final sharedPart = zip.findFile('xl/sharedStrings.xml');
      final shared = sharedPart == null
          ? const <String>[]
          : [for (final si in part(sharedPart).findAllElements('si', namespaceUri: '*')) _text(si)];
      final sheets = <int, ArchiveFile>{};
      for (final f in zip.files) {
        final n = RegExp(r'^xl/worksheets/sheet(\d+)\.xml$').firstMatch(f.name)?[1];
        if (n != null) sheets[int.parse(n)] = f;
      }
      final order = sheets.keys.toList()..sort();
      return [
        for (final n in order)
          [for (final row in part(sheets[n]!).findAllElements('row', namespaceUri: '*')) _sheetRow(row, shared)],
      ];
    } on ImportException {
      rethrow;
    } catch (_) {
      // The zip and XML packages report damaged files with several unrelated types.
      throw const ImportException(ImportProblem.brokenExcel);
    }
  }

  /// All text runs of a cell, without the phonetic hints Excel keeps in rPh.
  static String _text(XmlElement e) => e
      .findAllElements('t', namespaceUri: '*')
      .where((t) => t.parentElement?.name.local != 'rPh')
      .map((t) => t.innerText)
      .join();

  static List<String> _sheetRow(XmlElement row, List<String> shared) {
    final out = <String>[];
    for (final c in row.findElements('c', namespaceUri: '*')) {
      // Empty cells are left out of the file, so the position comes from the reference ("C7").
      final letters = RegExp('^[A-Z]+').firstMatch(c.getAttribute('r') ?? '')?[0];
      final at = letters == null ? out.length : letters.codeUnits.fold(0, (n, u) => n * 26 + u - 64) - 1;
      while (out.length <= at) {
        out.add('');
      }
      final value = c.findElements('v', namespaceUri: '*').firstOrNull?.innerText;
      out[at] = switch (c.getAttribute('t')) {
        's' => shared[int.parse(value!)],
        'inlineStr' => _text(c),
        _ => value ?? '',
      };
    }
    return out;
  }

  // --- Shared helpers ---

  static const _radioWords = ['radio', 'radyo', 'radyo', 'اذاع', 'راديو', 'رادیۆ'];
  static const _tvWords = ['tv', 'tele', 'تلف', 'قنا', 'تەلەفزیۆن', 'televîzyon'];

  static bool _hasAny(String text, List<String> words) => words.map(normalize).any(normalize(text).contains);

  static Kind? _kindFromText(String raw) {
    if (_hasAny(raw, _radioWords)) return Kind.radio;
    if (_hasAny(raw, _tvWords)) return Kind.tv;
    return null;
  }

  static Kind _guessKind(String url, String group, {String radioFlag = ''}) {
    final path = url.split('?').first.toLowerCase();
    final audio = ['.mp3', '.aac', '.ogg', '.m4a'].any(path.endsWith);
    final flagged = radioFlag.toLowerCase() == 'true' || radioFlag == '1';
    return audio || flagged || _hasAny(group, _radioWords) ? Kind.radio : Kind.tv;
  }

  static bool _startsWith(Uint8List b, List<int> head) =>
      b.length >= head.length && [for (var i = 0; i < head.length; i++) b[i] == head[i]].every((x) => x);

  /// Arabic CSV files saved by Excel on Windows are often in windows-1256 rather than UTF-8.
  static String _decode(Uint8List b) {
    if (_startsWith(b, const [0xFF, 0xFE])) return _utf16(b, Endian.little);
    if (_startsWith(b, const [0xFE, 0xFF])) return _utf16(b, Endian.big);
    try {
      return utf8.decode(b); // Also drops a byte order mark.
    } on FormatException {
      return fromWindows1256(b);
    }
  }

  static String fromWindows1256(List<int> bytes) =>
      String.fromCharCodes([for (final c in bytes) c < 128 ? c : _windows1256.codeUnitAt(c - 128)]);

  static String _utf16(Uint8List b, Endian endian) {
    final data = ByteData.sublistView(b);
    return String.fromCharCodes([for (var i = 2; i + 1 < b.length; i += 2) data.getUint16(i, endian)]);
  }

  /// Characters 128 to 255 of windows-1256.
  static const _windows1256 =
    '\u20AC\u067E\u201A\u0192\u201E\u2026\u2020\u2021\u02C6\u2030\u0679\u2039\u0152\u0686\u0698\u0688'
    '\u06AF\u2018\u2019\u201C\u201D\u2022\u2013\u2014\u06A9\u2122\u0691\u203A\u0153\u200C\u200D\u06BA'
    '\u00A0\u060C\u00A2\u00A3\u00A4\u00A5\u00A6\u00A7\u00A8\u00A9\u06BE\u00AB\u00AC\u00AD\u00AE\u00AF'
    '\u00B0\u00B1\u00B2\u00B3\u00B4\u00B5\u00B6\u00B7\u00B8\u00B9\u061B\u00BB\u00BC\u00BD\u00BE\u061F'
    '\u06C1\u0621\u0622\u0623\u0624\u0625\u0626\u0627\u0628\u0629\u062A\u062B\u062C\u062D\u062E\u062F'
    '\u0630\u0631\u0632\u0633\u0634\u0635\u0636\u00D7\u0637\u0638\u0639\u063A\u0640\u0641\u0642\u0643'
    '\u00E0\u0644\u00E2\u0645\u0646\u0647\u0648\u00E7\u00E8\u00E9\u00EA\u00EB\u0649\u064A\u00EE\u00EF'
    '\u064B\u064C\u064D\u064E\u00F4\u064F\u0650\u00F7\u0651\u00F9\u0652\u00FB\u00FC\u200E\u200F\u06D2';
}
