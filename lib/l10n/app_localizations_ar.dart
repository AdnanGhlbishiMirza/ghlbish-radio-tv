// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class StringsAr extends Strings {
  StringsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'Ghlbish Radio & TV';

  @override
  String get tabTv => 'تلفزيون';

  @override
  String get tabRadio => 'إذاعات';

  @override
  String get tabFavorites => 'المفضلة';

  @override
  String get kindTv => 'تلفزيون';

  @override
  String get kindRadio => 'إذاعة';

  @override
  String get searchTv => 'ابحث عن قناة';

  @override
  String get searchRadio => 'ابحث عن إذاعة';

  @override
  String get clearSearch => 'مسح البحث';

  @override
  String searchOnline(String query) {
    return 'ابحث في الإنترنت عن «$query»';
  }

  @override
  String get favoritesEmpty =>
      'اضغط على القلب بجانب أي قناة أو إذاعة لتظهر هنا.';

  @override
  String get noResults => 'لا توجد نتائج.';

  @override
  String get fieldCountry => 'الدولة';

  @override
  String get fieldCity => 'المدينة';

  @override
  String get fieldLanguage => 'اللغة';

  @override
  String get fieldCategory => 'التصنيف';

  @override
  String get fieldName => 'الاسم';

  @override
  String get unknown => 'غير محدد';

  @override
  String arrangedBy(String field) {
    return 'ترتيب: $field';
  }

  @override
  String get arrangeTitle => 'ترتيب القائمة حسب';

  @override
  String get sourceMine => 'قائمتي';

  @override
  String get sourceDirectory => 'دليل الإذاعات';

  @override
  String get sourceQuran => 'إذاعات القرآن';

  @override
  String get chooseCountry => 'اختر الدولة';

  @override
  String get loadFailed => 'تعذّر تحميل القائمة. تحقق من اتصال الإنترنت.';

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get cancel => 'إلغاء';

  @override
  String get save => 'حفظ';

  @override
  String get edit => 'تعديل';

  @override
  String get delete => 'حذف';

  @override
  String get saveToMine => 'حفظ في قائمتي';

  @override
  String optionsFor(String name) {
    return 'خيارات $name';
  }

  @override
  String favoriteAdd(String name) {
    return 'إضافة $name إلى المفضلة';
  }

  @override
  String favoriteRemove(String name) {
    return 'إزالة $name من المفضلة';
  }

  @override
  String get addOrImport => 'إضافة أو استيراد محطات';

  @override
  String get addStation => 'إضافة محطة';

  @override
  String get editStation => 'تعديل المحطة';

  @override
  String get importFile => 'استيراد من ملف M3U أو Excel';

  @override
  String get importLink => 'استيراد من رابط';

  @override
  String get importTitle => 'استيراد محطات';

  @override
  String get importAction => 'استيراد';

  @override
  String get importUrlLabel => 'رابط قائمة M3U أو ملف Excel';

  @override
  String get importKind => 'نوع المحطات في القائمة';

  @override
  String get kindAuto => 'تلقائي';

  @override
  String get restore => 'استعادة القنوات الأصلية';

  @override
  String get restored => 'عادت القنوات الأصلية كما كانت.';

  @override
  String imported(int tv, int radio, int skipped) {
    return 'تمت الإضافة: تلفزيون $tv، إذاعة $radio. المكرر الذي تخطيناه: $skipped.';
  }

  @override
  String get errorOpen => 'تعذّر فتح الملف أو الرابط.';

  @override
  String get errorEmpty => 'لم نجد أي محطة في الملف.';

  @override
  String get errorFormat =>
      'لم نتعرف على الملف. يجب أن يكون قائمة M3U، أو جدولًا يحوي صفه الأول «الاسم» و«الرابط».';

  @override
  String get errorOldExcel =>
      'هذا ملف Excel قديم (xls). احفظه بصيغة xlsx ثم أعد المحاولة.';

  @override
  String get errorBrokenExcel => 'تعذّرت قراءة ملف Excel.';

  @override
  String get errorTooLarge => 'الملف كبير جدًا.';

  @override
  String get logoLink => 'رابط الشعار (اختياري)';

  @override
  String get streamLinks => 'رابط البث';

  @override
  String chooseField(String field) {
    return 'اختيار $field';
  }

  @override
  String clearFilter(String field) {
    return 'إلغاء فرز $field';
  }

  @override
  String get statusLoading => 'جارٍ الاتصال…';

  @override
  String get statusPlaying => 'بث مباشر';

  @override
  String get statusPaused => 'متوقف مؤقتًا';

  @override
  String get statusFailed => 'البث غير متاح الآن';

  @override
  String get failedHint => 'البث غير متاح الآن، أو محجوب في بلدك.';

  @override
  String get play => 'تشغيل';

  @override
  String get pause => 'إيقاف مؤقت';

  @override
  String get stop => 'إيقاف وإغلاق';

  @override
  String get back => 'رجوع إلى القائمة';

  @override
  String get fullscreen => 'ملء الشاشة';

  @override
  String get exitFullscreen => 'الخروج من ملء الشاشة';

  @override
  String get appTheme => 'سمة التطبيق';

  @override
  String get themeSystem => 'مثل الجهاز';

  @override
  String get themeLight => 'فاتحة';

  @override
  String get themeDark => 'داكنة';

  @override
  String get appLanguage => 'لغة التطبيق';

  @override
  String get systemLanguage => 'لغة الهاتف';

  @override
  String get categoryGeneral => 'عامة';

  @override
  String get categoryNews => 'إخبارية';

  @override
  String get categoryEntertainment => 'ترفيهية';

  @override
  String get categoryQuran => 'قرآن كريم';

  @override
  String get categoryReligious => 'دينية';

  @override
  String get categorySports => 'رياضية';

  @override
  String get categoryKids => 'أطفال';

  @override
  String get categoryMovies => 'أفلام ومسلسلات';

  @override
  String get categoryDocumentary => 'وثائقية';

  @override
  String get categoryMusic => 'موسيقى';

  @override
  String get categoryCulture => 'ثقافية';

  @override
  String get categoryEducation => 'تعليمية';

  @override
  String get categoryBusiness => 'اقتصادية';

  @override
  String get streamLinksHelp => 'يمكن إضافة روابط بديلة، كل رابط في سطر.';

  @override
  String get previousStation => 'المحطة السابقة';

  @override
  String get nextStation => 'المحطة التالية';

  @override
  String get favoriteLists => 'قوائم المفضلة';

  @override
  String listsFor(String name) {
    return 'قوائم $name';
  }

  @override
  String get newList => 'قائمة جديدة';

  @override
  String get listName => 'اسم القائمة';

  @override
  String get listNameTaken => 'لديك قائمة بهذا الاسم.';

  @override
  String get renameList => 'إعادة تسمية القائمة';

  @override
  String get reorderLists => 'ترتيب القوائم';

  @override
  String get deleteList => 'حذف القائمة';

  @override
  String deleteListQuestion(String name) {
    return 'حذف قائمة «$name»؟';
  }

  @override
  String get deleteListNote => 'تبقى محطاتها في التطبيق وفي قوائمك الأخرى.';

  @override
  String get chooseStations => 'اختيار المحطات';

  @override
  String get searchStations => 'ابحث عن قناة أو إذاعة';

  @override
  String get listEmpty =>
      'هذه القائمة فارغة. اختر محطاتها من هنا، أو اضغط على القلب بجانب أي محطة.';

  @override
  String get done => 'تم';

  @override
  String get castTo => 'تشغيل على التلفزيون';

  @override
  String get castSearching => 'جارٍ البحث عن التلفزيونات في شبكتك…';

  @override
  String get castNone =>
      'لم يُعثر على تلفزيون. شغّل تلفزيوناً فيه Chromecast أو Google TV، وصِل الهاتف بشبكة الواي فاي نفسها.';

  @override
  String get castNoneDlna =>
      'كما تظهر هنا تلفزيونات LG وغيرها التي تدعم DLNA. إن لم يظهر تلفزيونك فافتح إعدادات الشبكة فيه وفعّل مشاركة المحتوى (DLNA أو Smart Share).';

  @override
  String get castDetails => 'تفاصيل من التلفزيون';

  @override
  String get castViaPhone =>
      'يمر البث عبر هاتفك إلى هذا التلفزيون، فأبقِ الهاتف متصلاً بالواي فاي.';

  @override
  String castConnectFailed(String name) {
    return 'تعذّر الاتصال بـ $name.';
  }

  @override
  String castingOn(String name) {
    return 'يعمل على $name';
  }

  @override
  String get castStop => 'العودة إلى الهاتف';

  @override
  String castLost(String name) {
    return 'انقطع الاتصال بـ $name.';
  }

  @override
  String get castVolume => 'صوت التلفزيون';

  @override
  String get castFailedHint =>
      'لم يتمكن التلفزيون من فتح هذا البث. جرّبه على الهاتف.';

  @override
  String get close => 'إغلاق';

  @override
  String get sleepTimer => 'مؤقت الإيقاف';

  @override
  String sleepMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count دقيقة',
      few: '$count دقائق',
      two: 'دقيقتان',
      one: 'دقيقة واحدة',
    );
    return '$_temp0';
  }

  @override
  String get sleepNote => 'تتوقف المحطة عند انتهاء الوقت.';

  @override
  String get sleepStart => 'بدء المؤقت';

  @override
  String get sleepOff => 'إلغاء المؤقت';
}
