import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/station.dart';
import 'names.dart';
import 'station_importer.dart';

/// Countries offered for the online radio directory, nearest first.
const directoryCountries = [
  'IQ', 'SA', 'EG', 'AE', 'KW', 'QA', 'BH', 'OM', 'YE', 'JO', 'PS', 'LB', 'SY', 'SD', 'LY', 'TN', 'DZ', 'MA', //
  'MR', 'SO', 'TR', 'IR', 'GB', 'FR', 'DE', 'ES', 'IT', 'NL', 'SE', 'US', 'CA', 'AU', 'IN', 'PK', 'ID', 'MY',
];

/// Free public directories: radio-browser.info for world radio, mp3quran.net for Quran radios.
class OnlineDirectory {
  OnlineDirectory(this.names, {http.Client? client}) : _client = client ?? http.Client();
  final Names names;
  final http.Client _client;

  static const _servers = ['de1.api.radio-browser.info', 'fi1.api.radio-browser.info', 'all.api.radio-browser.info'];
  static const _headers = {'User-Agent': 'LiveRadioTv/1.2'};

  Future<List<Station>> radiosOf(String countryCode) => _search({'countrycode': countryCode});
  Future<List<Station>> radiosNamed(String query) => _search({'name': query});

  Future<List<Station>> quranRadios(String uiLanguage) async {
    final language = const {'ar': 'ar', 'ckb': 'ar', 'tr': 'tr'}[uiLanguage] ?? 'eng';
    final body = await download(Uri.https('mp3quran.net', '/api/v3/radios', {'language': language}));
    return [
      for (final j in (jsonDecode(utf8.decode(body)) as Map)['radios'] as List)
        Station(
          id: 'mq:${j['id']}',
          name: (j['name'] as String).trim(),
          kind: Kind.radio,
          urls: [j['url'] as String],
          language: 'ar',
          category: 'quran',
        ),
    ];
  }

  Future<List<Station>> _search(Map<String, String> filter) async {
    final query = {...filter, 'hidebroken': 'true', 'order': 'clickcount', 'reverse': 'true', 'limit': '1000'};
    for (final server in _servers) {
      try {
        return _parse(utf8.decode(await download(Uri.https(server, '/json/stations/search', query))));
      } on Exception {
        if (server == _servers.last) rethrow;
      }
    }
    return const [];
  }

  List<Station> _parse(String json) {
    final seen = <String>{};
    final out = <Station>[];
    for (final j in jsonDecode(json) as List) {
      String text(String key) => (j[key] as String? ?? '').trim();
      final url = text('url_resolved').isEmpty ? text('url') : text('url_resolved');
      if (text('name').isEmpty || !StationImporter.isUrl(url) || !seen.add(url)) continue;
      out.add(Station(
        id: 'rb:${j['stationuuid']}',
        name: text('name'),
        kind: Kind.radio,
        urls: [url],
        country: names.parseCountry(text('countrycode')),
        city: names.parseCity(text('state')),
        language: names.parseLanguage(text('language')),
        category: Names.parseCategory(text('tags'), fallback: 'general'),
        logo: StationImporter.isUrl(text('favicon')) ? text('favicon') : '',
        hls: j['hls'] == 1,
      ));
    }
    return out;
  }

  Future<Uint8List> download(Uri url) async {
    final response = await _client.send(http.Request('GET', url)..headers.addAll(_headers)).timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) throw http.ClientException('HTTP ${response.statusCode}', url);
    final out = BytesBuilder(copy: false);
    await for (final chunk in response.stream.timeout(const Duration(seconds: 20))) {
      out.add(chunk);
      if (out.length > maxImportBytes) throw const ImportException(ImportProblem.tooLarge);
    }
    return out.takeBytes();
  }
}
