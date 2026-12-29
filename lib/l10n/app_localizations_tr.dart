// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class StringsTr extends Strings {
  StringsTr([String locale = 'tr']) : super(locale);

  @override
  String get appTitle => 'Ghlbish Radio & TV';

  @override
  String get tabTv => 'TV';

  @override
  String get tabRadio => 'Radyo';

  @override
  String get tabFavorites => 'Favoriler';

  @override
  String get kindTv => 'TV';

  @override
  String get kindRadio => 'Radyo';

  @override
  String get searchTv => 'Kanal ara';

  @override
  String get searchRadio => 'Radyo ara';

  @override
  String get clearSearch => 'Aramayı temizle';

  @override
  String searchOnline(String query) {
    return 'İnternette ara: “$query”';
  }

  @override
  String get favoritesEmpty =>
      'Burada görünmesi için kanalın veya radyonun yanındaki kalbe dokunun.';

  @override
  String get noResults => 'Sonuç yok.';

  @override
  String get fieldCountry => 'Ülke';

  @override
  String get fieldCity => 'Şehir';

  @override
  String get fieldLanguage => 'Dil';

  @override
  String get fieldCategory => 'Kategori';

  @override
  String get fieldName => 'Ad';

  @override
  String get unknown => 'Belirtilmemiş';

  @override
  String arrangedBy(String field) {
    return 'Sırala: $field';
  }

  @override
  String get arrangeTitle => 'Listeyi sırala';

  @override
  String get sourceMine => 'Listem';

  @override
  String get sourceDirectory => 'Radyo rehberi';

  @override
  String get sourceQuran => 'Kur\'an radyoları';

  @override
  String get chooseCountry => 'Ülke seçin';

  @override
  String get loadFailed =>
      'Liste yüklenemedi. İnternet bağlantınızı kontrol edin.';

  @override
  String get retry => 'Tekrar dene';

  @override
  String get cancel => 'İptal';

  @override
  String get save => 'Kaydet';

  @override
  String get edit => 'Düzenle';

  @override
  String get delete => 'Sil';

  @override
  String get saveToMine => 'Listeme kaydet';

  @override
  String optionsFor(String name) {
    return '$name seçenekleri';
  }

  @override
  String favoriteAdd(String name) {
    return '$name favorilere ekle';
  }

  @override
  String favoriteRemove(String name) {
    return '$name favorilerden çıkar';
  }

  @override
  String get addOrImport => 'Yayın ekle veya içe aktar';

  @override
  String get addStation => 'Yayın ekle';

  @override
  String get editStation => 'Yayını düzenle';

  @override
  String get importFile => 'M3U veya Excel dosyasından içe aktar';

  @override
  String get importLink => 'Bağlantıdan içe aktar';

  @override
  String get importTitle => 'Yayınları içe aktar';

  @override
  String get importAction => 'İçe aktar';

  @override
  String get importUrlLabel => 'M3U listesi veya Excel dosyası bağlantısı';

  @override
  String get importKind => 'Listede ne var?';

  @override
  String get kindAuto => 'Otomatik';

  @override
  String get restore => 'Özgün kanalları geri yükle';

  @override
  String get restored => 'Özgün kanallar geri yüklendi.';

  @override
  String imported(int tv, int radio, int skipped) {
    return 'Eklendi: TV $tv, radyo $radio. Atlanan yinelenenler: $skipped.';
  }

  @override
  String get errorOpen => 'Dosya veya bağlantı açılamadı.';

  @override
  String get errorEmpty => 'Dosyada yayın bulunamadı.';

  @override
  String get errorFormat =>
      'Dosya tanınmadı. M3U listesi ya da ilk satırında “Ad” ve “Bağlantı” bulunan bir tablo olmalı.';

  @override
  String get errorOldExcel =>
      'Bu eski bir Excel dosyası (xls). xlsx olarak kaydedip tekrar deneyin.';

  @override
  String get errorBrokenExcel => 'Excel dosyası okunamadı.';

  @override
  String get errorTooLarge => 'Dosya çok büyük.';

  @override
  String get logoLink => 'Logo bağlantısı (isteğe bağlı)';

  @override
  String get streamLinks => 'Yayın bağlantısı';

  @override
  String chooseField(String field) {
    return '$field seçin';
  }

  @override
  String clearFilter(String field) {
    return '$field filtresini kaldır';
  }

  @override
  String get statusLoading => 'Bağlanıyor…';

  @override
  String get statusPlaying => 'Canlı';

  @override
  String get statusPaused => 'Duraklatıldı';

  @override
  String get statusFailed => 'Bu yayın şu anda kullanılamıyor';

  @override
  String get failedHint => 'Yayın kapalı veya ülkenizde engellenmiş.';

  @override
  String get play => 'Oynat';

  @override
  String get pause => 'Duraklat';

  @override
  String get stop => 'Durdur ve kapat';

  @override
  String get back => 'Listeye dön';

  @override
  String get fullscreen => 'Tam ekran';

  @override
  String get exitFullscreen => 'Tam ekrandan çık';

  @override
  String get appTheme => 'Uygulama teması';

  @override
  String get themeSystem => 'Telefonla aynı';

  @override
  String get themeLight => 'Açık';

  @override
  String get themeDark => 'Koyu';

  @override
  String get appLanguage => 'Uygulama dili';

  @override
  String get systemLanguage => 'Telefon dili';

  @override
  String get categoryGeneral => 'Genel';

  @override
  String get categoryNews => 'Haber';

  @override
  String get categoryEntertainment => 'Eğlence';

  @override
  String get categoryQuran => 'Kur\'an';

  @override
  String get categoryReligious => 'Dini';

  @override
  String get categorySports => 'Spor';

  @override
  String get categoryKids => 'Çocuk';

  @override
  String get categoryMovies => 'Film ve dizi';

  @override
  String get categoryDocumentary => 'Belgesel';

  @override
  String get categoryMusic => 'Müzik';

  @override
  String get categoryCulture => 'Kültür';

  @override
  String get categoryEducation => 'Eğitim';

  @override
  String get categoryBusiness => 'Ekonomi';

  @override
  String get streamLinksHelp => 'Yedek bağlantılar yeni satırlara yazılabilir.';

  @override
  String get previousStation => 'Önceki istasyon';

  @override
  String get nextStation => 'Sonraki istasyon';

  @override
  String get favoriteLists => 'Favori listeleri';

  @override
  String listsFor(String name) {
    return '$name hangi listelerde?';
  }

  @override
  String get newList => 'Yeni liste';

  @override
  String get listName => 'Liste adı';

  @override
  String get listNameTaken => 'Bu adda bir listeniz zaten var.';

  @override
  String get renameList => 'Listeyi yeniden adlandır';

  @override
  String get reorderLists => 'Listeleri sırala';

  @override
  String get deleteList => 'Listeyi sil';

  @override
  String deleteListQuestion(String name) {
    return '“$name” silinsin mi?';
  }

  @override
  String get deleteListNote =>
      'İçindeki yayınlar uygulamada ve diğer listelerinizde kalır.';

  @override
  String get chooseStations => 'Yayınları seç';

  @override
  String get searchStations => 'Kanal veya radyo ara';

  @override
  String get listEmpty =>
      'Bu liste boş. Yayınlarını buradan seçin veya bir yayının yanındaki kalbe dokunun.';

  @override
  String get done => 'Bitti';

  @override
  String get castTo => 'Televizyonda oynat';

  @override
  String get castSearching => 'Ağınızda televizyon aranıyor…';

  @override
  String get castNone =>
      'Televizyon bulunamadı. Chromecast veya Google TV özellikli bir televizyonu açın ve telefonu aynı Wi-Fi ağına bağlayın.';

  @override
  String get castNoneDlna =>
      'DLNA destekli LG ve diğer televizyonlar da burada görünür. Televizyonunuz görünmüyorsa ağ ayarlarından içerik paylaşımını (DLNA veya Smart Share) açın.';

  @override
  String get castDetails => 'Televizyondan ayrıntılar';

  @override
  String get castViaPhone =>
      'Yayın bu televizyona telefonunuz üzerinden gider; telefonu Wi-Fi\'a bağlı tutun.';

  @override
  String castConnectFailed(String name) {
    return '$name ile bağlantı kurulamadı.';
  }

  @override
  String castingOn(String name) {
    return '$name üzerinde oynatılıyor';
  }

  @override
  String get castStop => 'Telefona dön';

  @override
  String castLost(String name) {
    return '$name bağlantısı kesildi.';
  }

  @override
  String get castVolume => 'Televizyon sesi';

  @override
  String get castFailedHint =>
      'Televizyon bu yayını açamadı. Telefonda deneyin.';

  @override
  String get close => 'Kapat';

  @override
  String get sleepTimer => 'Uyku zamanlayıcısı';

  @override
  String sleepMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dakika',
    );
    return '$_temp0';
  }

  @override
  String get sleepNote => 'Süre dolunca yayın durur.';

  @override
  String get sleepStart => 'Zamanlayıcıyı başlat';

  @override
  String get sleepOff => 'Zamanlayıcıyı kapat';
}
