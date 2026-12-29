// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Kurdish (`ku`).
class StringsKu extends Strings {
  StringsKu([String locale = 'ku']) : super(locale);

  @override
  String get appTitle => 'Ghlbish Radio & TV';

  @override
  String get tabTv => 'Televîzyon';

  @override
  String get tabRadio => 'Radyo';

  @override
  String get tabFavorites => 'Bijare';

  @override
  String get kindTv => 'Televîzyon';

  @override
  String get kindRadio => 'Radyo';

  @override
  String get searchTv => 'Li kanalekê bigere';

  @override
  String get searchRadio => 'Li radyoyekê bigere';

  @override
  String get clearSearch => 'Lêgerînê paqij bike';

  @override
  String searchOnline(String query) {
    return 'Li ser înternetê li “$query” bigere';
  }

  @override
  String get favoritesEmpty =>
      'Li dilê li kêleka kanal an radyoyê bixe da ku li vir xuya bibe.';

  @override
  String get noResults => 'Encam tune.';

  @override
  String get fieldCountry => 'Welat';

  @override
  String get fieldCity => 'Bajar';

  @override
  String get fieldLanguage => 'Ziman';

  @override
  String get fieldCategory => 'Kategorî';

  @override
  String get fieldName => 'Nav';

  @override
  String get unknown => 'Nediyar';

  @override
  String arrangedBy(String field) {
    return 'Rêzkirin: $field';
  }

  @override
  String get arrangeTitle => 'Lîsteyê rêz bike li gorî';

  @override
  String get sourceMine => 'Lîsteya min';

  @override
  String get sourceDirectory => 'Rêbera radyoyan';

  @override
  String get sourceQuran => 'Radyoyên Quranê';

  @override
  String get chooseCountry => 'Welatekî hilbijêre';

  @override
  String get loadFailed =>
      'Lîste nehat barkirin. Girêdana înternetê kontrol bike.';

  @override
  String get retry => 'Dîsa biceribîne';

  @override
  String get cancel => 'Betal bike';

  @override
  String get save => 'Tomar bike';

  @override
  String get edit => 'Biguherîne';

  @override
  String get delete => 'Jê bibe';

  @override
  String get saveToMine => 'Li lîsteya min tomar bike';

  @override
  String optionsFor(String name) {
    return 'Vebijarkên $name';
  }

  @override
  String favoriteAdd(String name) {
    return '$name li bijareyan zêde bike';
  }

  @override
  String favoriteRemove(String name) {
    return '$name ji bijareyan rake';
  }

  @override
  String get addOrImport => 'Zêdekirin an anîna weşanan';

  @override
  String get addStation => 'Weşanekê zêde bike';

  @override
  String get editStation => 'Weşanê biguherîne';

  @override
  String get importFile => 'Ji pelê M3U an Excel bîne';

  @override
  String get importLink => 'Ji girêdanekê bîne';

  @override
  String get importTitle => 'Anîna weşanan';

  @override
  String get importAction => 'Bîne';

  @override
  String get importUrlLabel => 'Girêdana lîsteya M3U an pelê Excel';

  @override
  String get importKind => 'Di lîsteyê de çi heye?';

  @override
  String get kindAuto => 'Otomatîk';

  @override
  String get restore => 'Kanalên destpêkê vegerîne';

  @override
  String get restored => 'Kanalên destpêkê vegeriyan.';

  @override
  String imported(int tv, int radio, int skipped) {
    return 'Hat zêdekirin: televîzyon $tv, radyo $radio. Dubare hatin derbaskirin: $skipped.';
  }

  @override
  String get errorOpen => 'Pel an girêdan venebû.';

  @override
  String get errorEmpty => 'Di pelê de tu weşan nehat dîtin.';

  @override
  String get errorFormat =>
      'Pel nehat naskirin. Divê lîsteya M3U be, an tabloyek ku rêza wê ya yekem “Nav” û “Girêdan” tê de be.';

  @override
  String get errorOldExcel =>
      'Ev pelê Excel ê kevn e (xls). Wek xlsx tomar bike û dîsa biceribîne.';

  @override
  String get errorBrokenExcel => 'Pelê Excel nehat xwendin.';

  @override
  String get errorTooLarge => 'Pel pir mezin e.';

  @override
  String get logoLink => 'Girêdana logoyê (ne mecbûrî)';

  @override
  String get streamLinks => 'Girêdana weşanê';

  @override
  String chooseField(String field) {
    return '$field hilbijêre';
  }

  @override
  String clearFilter(String field) {
    return 'Parzûna $field rake';
  }

  @override
  String get statusLoading => 'Tê girêdan…';

  @override
  String get statusPlaying => 'Zindî';

  @override
  String get statusPaused => 'Rawestandî';

  @override
  String get statusFailed => 'Ev weşan niha tune ye';

  @override
  String get failedHint =>
      'Weşan rawestiyaye, an li welatê te hatiye astengkirin.';

  @override
  String get play => 'Lê bixe';

  @override
  String get pause => 'Rawestîne';

  @override
  String get stop => 'Bisekinîne û bigire';

  @override
  String get back => 'Vegere lîsteyê';

  @override
  String get fullscreen => 'Dîmendera tije';

  @override
  String get exitFullscreen => 'Ji dîmendera tije derkeve';

  @override
  String get appTheme => 'Rûyê sepanê';

  @override
  String get themeSystem => 'Wekî telefonê';

  @override
  String get themeLight => 'Ronî';

  @override
  String get themeDark => 'Tarî';

  @override
  String get appLanguage => 'Zimanê sepanê';

  @override
  String get systemLanguage => 'Zimanê telefonê';

  @override
  String get categoryGeneral => 'Giştî';

  @override
  String get categoryNews => 'Nûçe';

  @override
  String get categoryEntertainment => 'Şahî';

  @override
  String get categoryQuran => 'Quran';

  @override
  String get categoryReligious => 'Olî';

  @override
  String get categorySports => 'Werzîş';

  @override
  String get categoryKids => 'Zarok';

  @override
  String get categoryMovies => 'Fîlm û rêzefîlm';

  @override
  String get categoryDocumentary => 'Belgefîlm';

  @override
  String get categoryMusic => 'Muzîk';

  @override
  String get categoryCulture => 'Çand';

  @override
  String get categoryEducation => 'Perwerde';

  @override
  String get categoryBusiness => 'Aborî';

  @override
  String get streamLinksHelp =>
      'Girêdanên din dikarin li rêzên nû bên nivîsandin.';

  @override
  String get previousStation => 'Stasyona berê';

  @override
  String get nextStation => 'Stasyona paşê';

  @override
  String get favoriteLists => 'Lîsteyên bijare';

  @override
  String listsFor(String name) {
    return '$name di kîjan lîsteyan de ye?';
  }

  @override
  String get newList => 'Lîsteya nû';

  @override
  String get listName => 'Navê lîsteyê';

  @override
  String get listNameTaken => 'Lîsteyek te bi vî navî heye.';

  @override
  String get renameList => 'Navê lîsteyê biguherîne';

  @override
  String get reorderLists => 'Lîsteyan rêz bike';

  @override
  String get deleteList => 'Lîsteyê jê bibe';

  @override
  String deleteListQuestion(String name) {
    return '“$name” bê jêbirin?';
  }

  @override
  String get deleteListNote =>
      'Weşanên wê di sepanê û lîsteyên te yên din de dimînin.';

  @override
  String get chooseStations => 'Weşanan hilbijêre';

  @override
  String get searchStations => 'Li kanal an radyoyekê bigere';

  @override
  String get listEmpty =>
      'Ev lîste vala ye. Weşanên wê ji vir hilbijêre, an li dilê li kêleka weşanekê bixe.';

  @override
  String get done => 'Temam';

  @override
  String get castTo => 'Li ser televîzyonê lê bixe';

  @override
  String get castSearching => 'Li tora te li televîzyonan digere…';

  @override
  String get castNone =>
      'Televîzyon nehat dîtin. Televîzyoneke bi Chromecast an Google TV veke, û telefonê bi heman tora Wi-Fi ve girê bide.';

  @override
  String get castNoneDlna =>
      'Televîzyonên LG û yên din ên bi DLNA jî li vir xuya dibin. Heke televîzyona te xuya nebe, di mîhengên wê yên torê de parvekirina naverokê (DLNA an Smart Share) veke.';

  @override
  String get castDetails => 'Hûrgiliyên ji televîzyonê';

  @override
  String get castViaPhone =>
      'Weşan bi rêya telefona te digihîje vê televîzyonê, loma telefonê bi Wi-Fi ve girêdayî bihêle.';

  @override
  String castConnectFailed(String name) {
    return 'Girêdan bi $name re çênebû.';
  }

  @override
  String castingOn(String name) {
    return 'Li ser $name lê dixe';
  }

  @override
  String get castStop => 'Vegere telefonê';

  @override
  String castLost(String name) {
    return 'Girêdana bi $name re qut bû.';
  }

  @override
  String get castVolume => 'Dengê televîzyonê';

  @override
  String get castFailedHint =>
      'Televîzyonê nikarî vê weşanê veke. Li ser telefonê biceribîne.';

  @override
  String get close => 'Bigire';

  @override
  String get sleepTimer => 'Demjimêra rawestandinê';

  @override
  String sleepMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count deqîqe',
    );
    return '$_temp0';
  }

  @override
  String get sleepNote => 'Dema ku wext qediya, qenal radiweste.';

  @override
  String get sleepStart => 'Demjimêrê bide destpêkirin';

  @override
  String get sleepOff => 'Demjimêrê bigire';
}
