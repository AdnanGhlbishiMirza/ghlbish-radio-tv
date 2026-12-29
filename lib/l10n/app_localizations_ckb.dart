// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Central Kurdish (`ckb`).
class StringsCkb extends Strings {
  StringsCkb([String locale = 'ckb']) : super(locale);

  @override
  String get appTitle => 'Ghlbish Radio & TV';

  @override
  String get tabTv => 'تەلەفزیۆن';

  @override
  String get tabRadio => 'ڕادیۆ';

  @override
  String get tabFavorites => 'دڵخوازەکان';

  @override
  String get kindTv => 'تەلەفزیۆن';

  @override
  String get kindRadio => 'ڕادیۆ';

  @override
  String get searchTv => 'گەڕان بۆ کەناڵ';

  @override
  String get searchRadio => 'گەڕان بۆ ڕادیۆ';

  @override
  String get clearSearch => 'سڕینەوەی گەڕان';

  @override
  String searchOnline(String query) {
    return 'گەڕان لە ئینتەرنێت بۆ «$query»';
  }

  @override
  String get favoritesEmpty =>
      'دڵەکەی تەنیشت هەر کەناڵ یان ڕادیۆیەک دابگرە بۆ ئەوەی لێرە دەربکەوێت.';

  @override
  String get noResults => 'هیچ ئەنجامێک نییە.';

  @override
  String get fieldCountry => 'وڵات';

  @override
  String get fieldCity => 'شار';

  @override
  String get fieldLanguage => 'زمان';

  @override
  String get fieldCategory => 'پۆل';

  @override
  String get fieldName => 'ناو';

  @override
  String get unknown => 'دیارینەکراو';

  @override
  String arrangedBy(String field) {
    return 'ڕیزکردن: $field';
  }

  @override
  String get arrangeTitle => 'لیستەکە ڕیز بکە بەپێی';

  @override
  String get sourceMine => 'لیستی من';

  @override
  String get sourceDirectory => 'ڕێبەری ڕادیۆکان';

  @override
  String get sourceQuran => 'ڕادیۆکانی قورئان';

  @override
  String get chooseCountry => 'وڵات هەڵبژێرە';

  @override
  String get loadFailed => 'لیستەکە بار نەبوو. پەیوەندیی ئینتەرنێتەکەت بپشکنە.';

  @override
  String get retry => 'هەوڵ بدەوە';

  @override
  String get cancel => 'هەڵوەشاندنەوە';

  @override
  String get save => 'پاشەکەوتکردن';

  @override
  String get edit => 'دەستکاری';

  @override
  String get delete => 'سڕینەوە';

  @override
  String get saveToMine => 'پاشەکەوت لە لیستی من';

  @override
  String optionsFor(String name) {
    return 'هەڵبژاردنەکانی $name';
  }

  @override
  String favoriteAdd(String name) {
    return 'زیادکردنی $name بۆ دڵخوازەکان';
  }

  @override
  String favoriteRemove(String name) {
    return 'لابردنی $name لە دڵخوازەکان';
  }

  @override
  String get addOrImport => 'زیادکردن یان هاوردەکردنی وێستگە';

  @override
  String get addStation => 'زیادکردنی وێستگە';

  @override
  String get editStation => 'دەستکاریی وێستگە';

  @override
  String get importFile => 'هاوردەکردن لە فایلی M3U یان Excel';

  @override
  String get importLink => 'هاوردەکردن لە بەستەر';

  @override
  String get importTitle => 'هاوردەکردنی وێستگەکان';

  @override
  String get importAction => 'هاوردەکردن';

  @override
  String get importUrlLabel => 'بەستەری لیستی M3U یان فایلی Excel';

  @override
  String get importKind => 'لیستەکە چی تێدایە؟';

  @override
  String get kindAuto => 'خۆکار';

  @override
  String get restore => 'گەڕاندنەوەی کەناڵە بنەڕەتییەکان';

  @override
  String get restored => 'کەناڵە بنەڕەتییەکان گەڕانەوە.';

  @override
  String imported(int tv, int radio, int skipped) {
    return 'زیادکرا: تەلەفزیۆن $tv، ڕادیۆ $radio. دووبارەکان پەڕێنران: $skipped.';
  }

  @override
  String get errorOpen => 'نەتوانرا فایل یان بەستەرەکە بکرێتەوە.';

  @override
  String get errorEmpty => 'هیچ وێستگەیەک لە فایلەکەدا نەدۆزرایەوە.';

  @override
  String get errorFormat =>
      'فایلەکە نەناسرایەوە. دەبێت لیستی M3U بێت، یان خشتەیەک کە ڕیزی یەکەمی «ناو» و «بەستەر»ی تێدابێت.';

  @override
  String get errorOldExcel =>
      'ئەمە فایلی کۆنی Excel ـە (xls). وەک xlsx پاشەکەوتی بکە و دووبارە هەوڵ بدەوە.';

  @override
  String get errorBrokenExcel => 'فایلی Excel نەخوێندرایەوە.';

  @override
  String get errorTooLarge => 'فایلەکە زۆر گەورەیە.';

  @override
  String get logoLink => 'بەستەری لۆگۆ (ئارەزوومەندانە)';

  @override
  String get streamLinks => 'بەستەری پەخش';

  @override
  String chooseField(String field) {
    return 'هەڵبژاردنی $field';
  }

  @override
  String clearFilter(String field) {
    return 'لابردنی پاڵاوتەی $field';
  }

  @override
  String get statusLoading => 'پەیوەندی دەکرێت…';

  @override
  String get statusPlaying => 'ڕاستەوخۆ';

  @override
  String get statusPaused => 'ڕاگیراوە';

  @override
  String get statusFailed => 'ئەم پەخشە ئێستا بەردەست نییە';

  @override
  String get failedHint => 'پەخشەکە وەستاوە، یان لە وڵاتەکەت داخراوە.';

  @override
  String get play => 'لێدان';

  @override
  String get pause => 'ڕاگرتن';

  @override
  String get stop => 'وەستاندن و داخستن';

  @override
  String get back => 'گەڕانەوە بۆ لیست';

  @override
  String get fullscreen => 'پڕ بە شاشە';

  @override
  String get exitFullscreen => 'دەرچوون لە پڕ بە شاشە';

  @override
  String get appTheme => 'ڕووکاری ئەپ';

  @override
  String get themeSystem => 'وەک مۆبایلەکە';

  @override
  String get themeLight => 'ڕووناک';

  @override
  String get themeDark => 'تاریک';

  @override
  String get appLanguage => 'زمانی ئەپ';

  @override
  String get systemLanguage => 'زمانی مۆبایل';

  @override
  String get categoryGeneral => 'گشتی';

  @override
  String get categoryNews => 'هەواڵ';

  @override
  String get categoryEntertainment => 'کات بەسەربردن';

  @override
  String get categoryQuran => 'قورئانی پیرۆز';

  @override
  String get categoryReligious => 'ئایینی';

  @override
  String get categorySports => 'وەرزش';

  @override
  String get categoryKids => 'منداڵان';

  @override
  String get categoryMovies => 'فیلم و زنجیرە';

  @override
  String get categoryDocumentary => 'بەڵگەفیلم';

  @override
  String get categoryMusic => 'مۆسیقا';

  @override
  String get categoryCulture => 'کولتووری';

  @override
  String get categoryEducation => 'پەروەردەیی';

  @override
  String get categoryBusiness => 'ئابووری';

  @override
  String get streamLinksHelp =>
      'دەتوانیت بەستەری یەدەگ لە دێڕی نوێ زیاد بکەیت.';

  @override
  String get previousStation => 'وێستگەی پێشوو';

  @override
  String get nextStation => 'وێستگەی دواتر';

  @override
  String get favoriteLists => 'لیستەکانی دڵخواز';

  @override
  String listsFor(String name) {
    return '$name لە کام لیستدایە؟';
  }

  @override
  String get newList => 'لیستی نوێ';

  @override
  String get listName => 'ناوی لیست';

  @override
  String get listNameTaken => 'لیستێکت بەم ناوە هەیە.';

  @override
  String get renameList => 'گۆڕینی ناوی لیست';

  @override
  String get reorderLists => 'ڕیزکردنی لیستەکان';

  @override
  String get deleteList => 'سڕینەوەی لیست';

  @override
  String deleteListQuestion(String name) {
    return '«$name» بسڕدرێتەوە؟';
  }

  @override
  String get deleteListNote =>
      'وێستگەکانی لە ئەپەکە و لیستەکانی ترتدا دەمێننەوە.';

  @override
  String get chooseStations => 'هەڵبژاردنی وێستگەکان';

  @override
  String get searchStations => 'گەڕان بۆ کەناڵ یان ڕادیۆ';

  @override
  String get listEmpty =>
      'ئەم لیستە بەتاڵە. لێرەوە وێستگەکانی هەڵبژێرە، یان دڵەکەی تەنیشت هەر وێستگەیەک دابگرە.';

  @override
  String get done => 'تەواو';

  @override
  String get castTo => 'لێدان لەسەر تەلەفزیۆن';

  @override
  String get castSearching => 'گەڕان بەدوای تەلەفزیۆن لە تۆڕەکەتدا…';

  @override
  String get castNone =>
      'هیچ تەلەفزیۆنێک نەدۆزرایەوە. تەلەفزیۆنێک کە Chromecast یان Google TV ی تێدایە هەڵبکە، و تەلەفۆنەکە بە هەمان تۆڕی وای فای ببەستەوە.';

  @override
  String get castNoneDlna =>
      'تەلەفزیۆنەکانی LG و ئەوانی تر کە DLNA یان تێدایە لێرەش دەردەکەون. ئەگەر تەلەفزیۆنەکەت دەرنەکەوت، لە ڕێکخستنەکانی تۆڕی تەلەفزیۆنەکە هاوبەشکردنی ناوەڕۆک (DLNA یان Smart Share) چالاک بکە.';

  @override
  String get castDetails => 'وردەکاری لە تەلەفزیۆنەوە';

  @override
  String get castViaPhone =>
      'پەخشەکە لە ڕێگەی تەلەفۆنەکەتەوە دەگاتە ئەم تەلەفزیۆنە، بۆیە تەلەفۆنەکە بە وای فایەوە ببەستراوی بهێڵەرەوە.';

  @override
  String castConnectFailed(String name) {
    return 'نەتوانرا پەیوەندی بە $name بکرێت.';
  }

  @override
  String castingOn(String name) {
    return 'لەسەر $name لێدەدرێت';
  }

  @override
  String get castStop => 'گەڕانەوە بۆ تەلەفۆن';

  @override
  String castLost(String name) {
    return 'پەیوەندی لەگەڵ $name پچڕا.';
  }

  @override
  String get castVolume => 'دەنگی تەلەفزیۆن';

  @override
  String get castFailedHint =>
      'تەلەفزیۆنەکە نەیتوانی ئەم پەخشە بکاتەوە. لەسەر تەلەفۆن تاقی بکەرەوە.';

  @override
  String get close => 'داخستن';

  @override
  String get sleepTimer => 'کاتژمێری وەستاندن';

  @override
  String sleepMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count خولەک',
    );
    return '$_temp0';
  }

  @override
  String get sleepNote => 'کاتێک کاتەکە تەواو دەبێت، کەناڵەکە دەوەستێت.';

  @override
  String get sleepStart => 'دەستپێکردنی کاتژمێر';

  @override
  String get sleepOff => 'کوژاندنەوەی کاتژمێر';
}
