import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:live_player/data/names.dart';
import 'package:live_player/data/online_directory.dart';
import 'package:live_player/data/station_filter.dart';
import 'package:live_player/data/station_importer.dart';
import 'package:live_player/data/station_store.dart';
import 'package:live_player/data/stream_text.dart';
import 'package:live_player/models/station.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final names = Names.parse(File('assets/names.json').readAsStringSync());
  final importer = StationImporter(names);
  Uint8List bytes(String s) => utf8.encode(s);

  group('names', () {
    test('any spelling gives one stored value', () {
      for (final raw in ['IQ', 'Iraq', 'العراق', 'عێراق', 'Îraq', 'Irak', 'iraq;jordan']) {
        expect(names.parseCountry(raw), 'IQ', reason: raw);
      }
      for (final raw in ['ar', 'ara', 'Arabic', 'عربي', 'العربية', 'Arapça', 'عەرەبی']) {
        expect(names.parseLanguage(raw), 'ar', reason: raw);
      }
      for (final raw in ['ckb', 'Kurdish', 'الكردية', 'کوردی', 'Kürtçe', 'Kurdî']) {
        expect(names.parseLanguage(raw), 'ku', reason: raw);
      }
      for (final raw in ['أربيل', 'هەولێر', 'Hewlêr', 'Erbil', 'Erbil Governorate']) {
        expect(names.parseCity(raw), 'Erbil', reason: raw);
      }
      expect([for (final c in ['Baghdād', 'As Sulaymānīyah', 'Karbalā’', 'Uruk']) names.parseCity(c)], ['Baghdad', 'Sulaymaniyah', 'Karbala', 'Uruk']);
      expect([for (final l in ['arabic.', 'central kurdish,kurdi']) names.parseLanguage(l)], ['ar', 'ku']);
    });

    test('categories are recognised in all interface languages', () {
      for (final MapEntry(:key, :value) in {
        'news': ['News;Public', 'أخبار', 'إخبارية', 'هەواڵ', 'Haber', 'Nûçe'],
        'quran': ['Radio Quran', 'قرآن كريم', "Kur'an"],
        'documentary': ['Belgefîlm', 'وثائقية', 'بەڵگەفیلم'],
        'movies': ['أفلام ومسلسلات', 'Film ve dizi'],
        'general': ['عامة', 'گشتی', 'Genel'],
      }.entries) {
        for (final raw in value) {
          expect(Names.parseCategory(raw), key, reason: raw);
        }
      }
      expect(Names.parseCategory('Weather'), 'Weather');
    });
  });

  test('bundled channels are complete and use stored values', () {
    final all = [
      for (final j in jsonDecode(File('assets/channels.json').readAsStringSync()) as List)
        Station.fromJson(j as Map<String, dynamic>),
    ];
    expect({for (final s in all) s.id}.length, all.length);
    for (final s in all) {
      expect(s.urls.every(StationImporter.isUrl), isTrue, reason: s.name);
      expect(names.parseCountry(s.country), s.country, reason: s.name);
      expect(names.parseLanguage(s.language), s.language, reason: s.name);
      expect(names.parseCity(s.city), s.city, reason: s.name);
      expect(categoryKeys, contains(s.category), reason: s.name);
      names.ui = 'ckb';
      if (s.city.isNotEmpty) expect(names.city(s.city), isNot(s.city), reason: s.city);
      if (s.logo.isNotEmpty) expect(File(s.logo).existsSync(), isTrue, reason: '${s.name}: ${s.logo}');
    }
  });

  test('stream text is cleaned and read in the right encoding', () {
    Station radio(String language, [String country = '']) =>
        Station(id: 'r', name: 'راديو دهوك', latin: 'Radio Duhok', kind: Kind.radio, urls: const ['https://r'], language: language, country: country);
    final ku = radio('ku', 'IQ'), tr = radio('ku', 'TR'), fr = radio('fr', 'FR');
    // "فيروز" in windows-1256 and "Şarkı ışığı" in windows-1254, both taken for Latin-1.
    expect(streamText(String.fromCharCodes([0xDD, 0xED, 0xD1, 0xE6, 0xD2]), radio('ar')), 'فيروز');
    expect(streamText('Þarký ýþýðý', tr), 'Şarkı ışığı');
    expect(streamText('Céline  Dion - Été ', fr), 'Céline Dion - Été');
    expect(streamText('شڤان پەروەر - کینە ئەم', ku), 'شڤان پەروەر - کینە ئەم');
    expect(streamText(' - Kine Em', ku), 'Kine Em');
    for (final useless in [null, '', ' - ', 'N/A', 'Unknown', 'https://zeno.fm', 'RADIO DUHOK', 'راديو دهوك']) {
      expect(streamText(useless, ku), isNull, reason: useless);
    }
  });

  group('import', () {
    test('logos come from playlists and tables', () {
      final m3u = importer.parse(bytes('#EXTM3U\n#EXTINF:-1 tvg-logo="https://x/l.png",A\nhttps://x/a\n#EXTINF:-1 tvg-logo="l.png",B\nhttps://x/b'));
      expect([for (final s in m3u) s.logo], ['https://x/l.png', '']);
      expect(importer.parse(bytes('الاسم,الرابط,الشعار\nأ,https://x/a,https://x/l.png')).single.logo, 'https://x/l.png');
    });


    test('M3U attributes become filter values', () {
      final r = importer.parse(bytes('''
#EXTM3U
#EXTINF:-1 tvg-id="AlIraqia.iq@SD" tvg-language="Arabic" group-title="News, Public",Al Iraqia, HD
#EXTVLCOPT:http-user-agent=Player/1=x
https://a.tv/live.m3u8
#EXTINF:-1 tvg-country="SA" group-title="Radio Quran",إذاعة
http://a.tv/quran
#EXTINF:-1,بلا وصف
https://a.tv/x.mp3
#EXTINF:-1,مكرر
https://a.tv/x.mp3
'''));
      expect(r.length, 3);
      expect((r[0].name, r[0].kind, r[0].country, r[0].language, r[0].category), ('Al Iraqia, HD', Kind.tv, 'IQ', 'ar', 'news'));
      expect(r[0].headers, {'User-Agent': 'Player/1=x'});
      expect((r[1].kind, r[1].country, r[1].category), (Kind.radio, 'SA', 'quran'));
      expect(r[1].headers, isEmpty);
      expect(r[2].kind, Kind.radio);
    });

    test('Excel workbook, with cells skipped as Excel does', () {
      const shared = ['الاسم', 'النوع', 'الدولة', 'المدينة', 'اللغة', 'التصنيف', 'الرابط', 'سومر', 'إذاعة', 'العراق', 'بغداد', 'https://a.iq/s'];
      String s(String ref, int i) => '<c r="$ref" t="s"><v>$i</v></c>';
      final header = [for (var i = 0; i < 7; i++) s('${'ABCDEFG'[i]}1', i)].join();
      final row = s('A2', 7) + s('B2', 8) + s('C2', 9) + s('D2', 10) + s('G2', 11);
      const inline = '<c r="A3" t="inlineStr"><is><t>قناة</t></is></c><c r="G3" t="inlineStr"><is><t>https://a.iq/t</t></is></c>';
      const ns = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
      final zip = Archive()
        ..addFile(ArchiveFile.bytes('xl/worksheets/sheet1.xml',
            bytes('<x:worksheet xmlns:x="$ns" xmlns="$ns"><sheetData><row>$header</row><row>$row</row><row>$inline</row></sheetData></x:worksheet>')))
        ..addFile(ArchiveFile.bytes('xl/sharedStrings.xml', bytes('<sst xmlns="$ns">${[for (final t in shared) '<si><t>$t</t></si>'].join()}</sst>')));
      final r = importer.parse(Uint8List.fromList(ZipEncoder().encode(zip)));
      expect([for (final s in r) s.name], ['سومر', 'قناة']);
      expect((r[0].kind, r[0].country, r[0].city), (Kind.radio, 'IQ', 'Baghdad'));
    });

    test('the Excel template that ships with the app', () {
      final r = importer.parse(File('station_template.xlsx').readAsBytesSync());
      expect(r, hasLength(2));
      expect((r[0].kind, r[0].country, r[0].city, r[0].category), (Kind.tv, 'IQ', 'Baghdad', 'general'));
      expect(r[1].kind, Kind.radio);
    });

    test('Arabic CSV in the windows-1256 encoding', () {
      const table = {'ا': 0xC7, 'ل': 0xE1, 'س': 0xD3, 'م': 0xE3, 'ر': 0xD1, 'ب': 0xC8, 'ط': 0xD8, 'ق': 0xDE, 'ن': 0xE4, 'ة': 0xC9};
      Uint8List cp1256(String s) => Uint8List.fromList([for (final c in s.split('')) table[c] ?? c.codeUnitAt(0)]);
      final r = importer.parse(cp1256('الاسم;الرابط\r\n"قناة; 1";https://a.b/1\r\n'));
      expect(r.single.name, 'قناة; 1');
    });

    test('unusable files are explained', () {
      Matcher fails(ImportProblem p) => throwsA(isA<ImportException>().having((e) => e.problem, 'problem', p));
      expect(() => importer.parse(bytes('hello')), fails(ImportProblem.unknownFormat));
      expect(() => importer.parse(bytes('name,url\nx,none')), fails(ImportProblem.empty));
      expect(() => importer.parse(Uint8List.fromList([0xD0, 0xCF, 0x11])), fails(ImportProblem.oldExcel));
      expect(() => importer.parse(Uint8List.fromList([0x50, 0x4B, 3, 4, 9])), throwsA(isA<ImportException>()));
    });
  });

  test('filters combine, and a new country clears the city', () {
    Station s(String id, String country, String city, String category) =>
        Station(id: id, name: id, kind: Kind.tv, urls: ['https://$id'], country: country, city: city, category: category);
    final all = [s('a', 'IQ', 'Baghdad', 'general'), s('b', 'IQ', 'Erbil', 'news'), s('c', 'QA', 'Doha', 'news'), s('d', '', '', '')];
    String label(Field f, String v) => v;
    final iraq = const StationFilter().choose(Field.country, 'IQ');
    expect(iraq.options(Field.city, all, label), ['Baghdad', 'Erbil']);
    expect([for (final x in iraq.choose(Field.category, 'news').apply(all)) x.id], ['b']);
    expect([for (final x in iraq.choose(Field.city, 'Baghdad').choose(Field.country, 'QA').apply(all)) x.id], ['c']);
    expect(const StationFilter().arrange(all, label).keys, ['IQ', 'QA', '']);
  });

  test('radio directory falls through to the next server', () async {
    final asked = <String>[];
    final directory = OnlineDirectory(names, client: MockClient((request) async {
      asked.add(request.url.host);
      if (asked.length == 1) return http.Response('down', 502);
      return http.Response.bytes(bytes('''[
        {"stationuuid":"1","name":" راديو ","url":"http://a/pls","url_resolved":"http://a/live","hls":0,"countrycode":"IQ","state":"Baghdad","language":"arabic","tags":"local news,talk"},
        {"stationuuid":"2","name":"dup","url":"http://a/live","url_resolved":"","hls":0},
        {"stationuuid":"3","name":"","url":"http://b","url_resolved":"","hls":0},
        {"stationuuid":"4","name":"HLS","url":"http://c","url_resolved":"","hls":1,"state":null}]'''), 200);
    }));
    final r = await directory.radiosOf('IQ');
    expect(asked, hasLength(2));
    expect([for (final s in r) s.name], ['راديو', 'HLS']);
    expect((r[0].city, r[0].language, r[0].category), ('Baghdad', 'ar', 'news'));
    expect(r[1].hls, isTrue);
  });

  test('saved stations survive a restart', () async {
    final folder = Directory.systemTemp.createTempSync();
    addTearDown(() => folder.deleteSync(recursive: true));
    const s = Station(id: 'x', name: 'قناة', kind: Kind.tv, urls: ['https://a', 'https://b'], country: 'IQ', hls: true, headers: {'Referer': 'r'});
    final store = StationStore(folder);
    store.saveStations('mine', const []).ignore();
    await store.saveStations('mine', [s]);
    expect((await StationStore(folder).stations('mine')).single.toJson(), s.toJson());
    expect((await store.favoriteLists()).single.stations, isEmpty);
  });
}
