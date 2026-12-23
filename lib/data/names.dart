import 'dart:convert';

import 'package:flutter/services.dart';

/// Country, language and city names in every interface language (assets/names.json,
/// from Unicode CLDR), and the way back from any spelling to one stored value.
class Names {
  Names._(this._order, this._countries, this._languages, this._cities) {
    _countries.forEach((code, names) => _index(_countryIndex, code, [code, ...names]));
    _countryIndex.addAll({
      'uk': 'GB', 'usa': 'US', 'uae': 'AE', 'ksa': 'SA', 'turkiye': 'TR', 'türkiye': 'TR', //
      'the united arab emirates': 'AE', 'the united states of america': 'US',
      'the united kingdom of great britain and northern ireland': 'GB',
      'المملكه العربيه السعوديه': 'SA', 'الامارات العربيه المتحده': 'AE', 'سوريه': 'SY',
      'الولايات المتحده': 'US', 'الولايات المتحده الامريكيه': 'US', 'المملكه المتحده': 'GB',
    });
    _languages.forEach((code, names) => _index(_languageIndex, code, [code, ...names]));
    _languageIndex.addAll({
      'ara': 'ar', 'eng': 'en', 'fra': 'fr', 'fre': 'fr', 'tur': 'tr', 'fas': 'fa', 'per': 'fa', //
      'deu': 'de', 'ger': 'de', 'spa': 'es', 'rus': 'ru', 'kur': 'ku', 'ckb': 'ku', 'kmr': 'ku',
      'central kurdish': 'ku', 'sorani': 'ku', 'kurmanji': 'ku', 'kurmancî': 'ku', 'farsi': 'fa', 'assyrian': 'syr',
      'عربي': 'ar', 'عربيه': 'ar', 'انجليزي': 'en', 'انجليزيه': 'en', 'الانكليزيه': 'en',
      'انكليزي': 'en', 'انكليزيه': 'en', 'فرنسي': 'fr', 'فرنسيه': 'fr', 'تركي': 'tr',
      'تركيه': 'tr', 'فارسي': 'fa', 'فارسيه': 'fa', 'كردي': 'ku', 'كرديه': 'ku', 'كوردي': 'ku',
      'كورديه': 'ku', 'اشوري': 'syr', 'سرياني': 'syr',
    });
    for (final names in _cities) {
      _index(_cityIndex, names.first, names);
      _cityNames[names.first] = names;
    }
    _cityIndex.addAll({'مكه': 'Mecca', 'makkah': 'Mecca', 'المدينه': 'Medina', 'dohuk': 'Duhok', 'slemani': 'Sulaymaniyah',
      'as sulaymaniyah': 'Sulaymaniyah', 'arbil': 'Erbil', 'al basrah': 'Basra', 'ninawa': 'Mosul'});
  }

  factory Names.parse(String json) {
    final j = jsonDecode(json) as Map<String, dynamic>;
    Map<String, List<String>> table(String key) =>
        (j[key] as Map).map((k, v) => MapEntry(k as String, (v as List).cast<String>()));
    return Names._(
      (j['order'] as List).cast<String>(),
      table('countries'),
      table('languages'),
      [for (final c in j['cities'] as List) (c as List).cast<String>()],
    );
  }

  static Future<Names> load() async => Names.parse(await rootBundle.loadString('assets/names.json'));

  final List<String> _order;
  final Map<String, List<String>> _countries;
  final Map<String, List<String>> _languages;
  final List<List<String>> _cities;
  final _countryIndex = <String, String>{};
  final _languageIndex = <String, String>{};
  final _cityIndex = <String, String>{};
  final _cityNames = <String, List<String>>{};

  /// Interface language used by the lookups below.
  String ui = 'en';

  String country(String stored) => _show(_countries, stored);
  String language(String stored) => _show(_languages, stored);
  String city(String stored) => _show(_cityNames, stored);

  String parseCountry(String raw) => _find(_countryIndex, _first(raw));
  String parseLanguage(String raw) => _find(_languageIndex, _first(raw));
  String parseCity(String raw) {
    final city = raw.trim();
    final plain = city.replaceFirst(RegExp(r'\s+(governorate|province|city)$', caseSensitive: false), '');
    return _cityIndex[normalize(plain)] ?? city;
  }

  /// [fallback] is returned when nothing matches; without it the text stays as written.
  static String parseCategory(String raw, {String? fallback}) {
    final text = normalize(raw);
    if (text.isEmpty) return fallback ?? '';
    if (categoryWords.containsKey(text)) return text;
    for (final MapEntry(:key, :value) in categoryWords.entries) {
      if (value.map(normalize).any(text.contains)) return key;
    }
    return fallback ?? _first(raw);
  }

  /// Checked in this order, so "Radio Quran; religious" is Quran.
  static const categoryWords = {
    'quran': ['quran', 'coran', 'kuran', 'قران', 'قورئان'],
    'news': ['news', 'talk', 'politic', 'haber', 'nûçe', 'اخبار', 'خبري', 'هەواڵ'],
    'religious': ['relig', 'islam', 'christ', 'dini', 'olî', 'ديني', 'اسلامي', 'ئایینی'],
    'sports': ['sport', 'football', 'spor', 'رياض', 'وەرزش'],
    'kids': ['kids', 'children', 'animation', 'cartoon', 'çocuk', 'zarok', 'اطفال', 'منداڵ'],
    'documentary': ['documentary', 'belgesel', 'belgefîlm', 'وثائق', 'بەڵگەفیلم', 'دیکۆمێنت'],
    'movies': ['movie', 'series', 'cinema', 'film', 'dizi', 'fîlm', 'افلام', 'مسلسل', 'دراما', 'فیلم'],
    'business': ['business', 'econom', 'ekonomi', 'aborî', 'اقتصاد', 'ئابووری'],
    'education': ['education', 'science', 'eğitim', 'perwerde', 'تعليم', 'پەروەردە'],
    'culture': ['cultur', 'kültür', 'çand', 'ثقاف', 'کولتوور'],
    'music': ['music', 'pop', 'rock', 'hits', 'tarab', 'jazz', 'dance', 'classical', 'müzik', 'mûzîk', 'muzîk', 'موسيق', 'اغاني', 'طرب', 'مۆسیقا', 'گۆرانی'],
    'entertainment': ['entertain', 'comedy', 'lifestyle', 'family', 'variety', 'eğlence', 'şahî', 'ترفيه', 'منوع', 'کات بەسەربردن'],
    'general': ['general', 'public', 'undefined', 'genel', 'giştî', 'عام', 'گشتی'],
  };

  String _show(Map<String, List<String>> table, String stored) {
    final at = _order.indexOf(ui);
    return table[stored]?[at < 0 ? 0 : at] ?? stored;
  }

  static void _index(Map<String, String> index, String stored, List<String> names) {
    for (final n in names) {
      index.putIfAbsent(normalize(n), () => stored);
    }
  }

  static String _find(Map<String, String> index, String raw) => index[normalize(raw)] ?? raw;
  static String _first(String raw) => raw.split(RegExp('[;,،/]')).first.trim().replaceFirst(RegExp(r'\.$'), '');
}

final _latin = {
  for (final MapEntry(:key, :value) in const {
    'a': 'āáàâäã', 'c': 'çč', 'e': 'êéèëē', 'g': 'ğ', 'h': 'ḩḥ', 'i': 'ıîíìïī', 'o': 'ôóòöō', 's': 'şšș', 'u': 'ûúùüū', //
    '': "’‘ʼʻ'`",
  }.entries)
    for (final c in value.runes) c: key,
};

/// Folds case, diacritics and the letter variants of Arabic, Kurdish and Turkish,
/// so that "اذاعه القران" finds "إذاعة القرآن" and "Istanbul" finds "İstanbul".
String normalize(String s) {
  final out = StringBuffer();
  for (final c in s.trim().toLowerCase().runes) {
    if ((c >= 0x64B && c <= 0x652) || c == 0x640 || c == 0x307 || c == 0x200C) continue;
    out.write(switch (c) {
      0x623 || 0x625 || 0x622 || 0x671 => 'ا',
      0x629 => 'ه',
      0x649 || 0x6CC => 'ي',
      0x6A9 => 'ك',
      _ => _latin[c] ?? String.fromCharCode(c),
    });
  }
  return out.toString();
}
