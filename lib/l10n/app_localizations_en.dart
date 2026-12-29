// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class StringsEn extends Strings {
  StringsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Ghlbish Radio & TV';

  @override
  String get tabTv => 'TV';

  @override
  String get tabRadio => 'Radio';

  @override
  String get tabFavorites => 'Favorites';

  @override
  String get kindTv => 'TV';

  @override
  String get kindRadio => 'Radio';

  @override
  String get searchTv => 'Search channels';

  @override
  String get searchRadio => 'Search radio stations';

  @override
  String get clearSearch => 'Clear search';

  @override
  String searchOnline(String query) {
    return 'Search online for “$query”';
  }

  @override
  String get favoritesEmpty =>
      'Tap the heart next to a channel or station to keep it here.';

  @override
  String get noResults => 'No results.';

  @override
  String get fieldCountry => 'Country';

  @override
  String get fieldCity => 'City';

  @override
  String get fieldLanguage => 'Language';

  @override
  String get fieldCategory => 'Category';

  @override
  String get fieldName => 'Name';

  @override
  String get unknown => 'Not specified';

  @override
  String arrangedBy(String field) {
    return 'Sort: $field';
  }

  @override
  String get arrangeTitle => 'Sort the list by';

  @override
  String get sourceMine => 'My list';

  @override
  String get sourceDirectory => 'World directory';

  @override
  String get sourceQuran => 'Quran radios';

  @override
  String get chooseCountry => 'Choose a country';

  @override
  String get loadFailed =>
      'Could not load the list. Check your internet connection.';

  @override
  String get retry => 'Try again';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get edit => 'Edit';

  @override
  String get delete => 'Delete';

  @override
  String get saveToMine => 'Save to my list';

  @override
  String optionsFor(String name) {
    return 'Options for $name';
  }

  @override
  String favoriteAdd(String name) {
    return 'Add $name to favorites';
  }

  @override
  String favoriteRemove(String name) {
    return 'Remove $name from favorites';
  }

  @override
  String get addOrImport => 'Add or import stations';

  @override
  String get addStation => 'Add a station';

  @override
  String get editStation => 'Edit station';

  @override
  String get importFile => 'Import from M3U or Excel file';

  @override
  String get importLink => 'Import from a link';

  @override
  String get importTitle => 'Import stations';

  @override
  String get importAction => 'Import';

  @override
  String get importUrlLabel => 'Link to an M3U list or Excel file';

  @override
  String get importKind => 'What does the list contain?';

  @override
  String get kindAuto => 'Detect';

  @override
  String get restore => 'Restore original channels';

  @override
  String get restored => 'The original channels are back.';

  @override
  String imported(int tv, int radio, int skipped) {
    return 'Added — TV: $tv, radio: $radio. Duplicates skipped: $skipped.';
  }

  @override
  String get errorOpen => 'Could not open the file or link.';

  @override
  String get errorEmpty => 'No stations were found in the file.';

  @override
  String get errorFormat =>
      'File not recognised. It must be an M3U list, or a table whose first row has “Name” and “URL”.';

  @override
  String get errorOldExcel =>
      'This is an old Excel file (xls). Save it as xlsx and try again.';

  @override
  String get errorBrokenExcel => 'The Excel file could not be read.';

  @override
  String get errorTooLarge => 'The file is too large.';

  @override
  String get logoLink => 'Logo link (optional)';

  @override
  String get streamLinks => 'Stream link';

  @override
  String chooseField(String field) {
    return 'Choose $field';
  }

  @override
  String clearFilter(String field) {
    return 'Clear $field filter';
  }

  @override
  String get statusLoading => 'Connecting…';

  @override
  String get statusPlaying => 'Live';

  @override
  String get statusPaused => 'Paused';

  @override
  String get statusFailed => 'This stream is not available right now';

  @override
  String get failedHint =>
      'The stream is off the air, or blocked in your country.';

  @override
  String get play => 'Play';

  @override
  String get pause => 'Pause';

  @override
  String get stop => 'Stop and close';

  @override
  String get back => 'Back to the list';

  @override
  String get fullscreen => 'Full screen';

  @override
  String get exitFullscreen => 'Exit full screen';

  @override
  String get appTheme => 'App theme';

  @override
  String get themeSystem => 'Same as phone';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get appLanguage => 'App language';

  @override
  String get systemLanguage => 'Phone language';

  @override
  String get categoryGeneral => 'General';

  @override
  String get categoryNews => 'News';

  @override
  String get categoryEntertainment => 'Entertainment';

  @override
  String get categoryQuran => 'Quran';

  @override
  String get categoryReligious => 'Religious';

  @override
  String get categorySports => 'Sports';

  @override
  String get categoryKids => 'Kids';

  @override
  String get categoryMovies => 'Movies & series';

  @override
  String get categoryDocumentary => 'Documentary';

  @override
  String get categoryMusic => 'Music';

  @override
  String get categoryCulture => 'Culture';

  @override
  String get categoryEducation => 'Education';

  @override
  String get categoryBusiness => 'Business';

  @override
  String get streamLinksHelp => 'Backup links can go on new lines.';

  @override
  String get previousStation => 'Previous station';

  @override
  String get nextStation => 'Next station';

  @override
  String get favoriteLists => 'Favorite lists';

  @override
  String listsFor(String name) {
    return 'Lists with $name';
  }

  @override
  String get newList => 'New list';

  @override
  String get listName => 'List name';

  @override
  String get listNameTaken => 'You already have a list with this name.';

  @override
  String get renameList => 'Rename list';

  @override
  String get reorderLists => 'Reorder lists';

  @override
  String get deleteList => 'Delete list';

  @override
  String deleteListQuestion(String name) {
    return 'Delete “$name”?';
  }

  @override
  String get deleteListNote =>
      'Its stations stay in the app and in your other lists.';

  @override
  String get chooseStations => 'Choose stations';

  @override
  String get searchStations => 'Search channels and radio';

  @override
  String get listEmpty =>
      'This list is empty. Choose its stations here, or tap the heart next to any station.';

  @override
  String get done => 'Done';

  @override
  String get castTo => 'Play on TV';

  @override
  String get castSearching => 'Looking for TVs on your network…';

  @override
  String get castNone =>
      'No TV found. Turn on a TV with Chromecast or Google TV, and connect the phone to the same Wi-Fi network.';

  @override
  String get castNoneDlna =>
      'LG and other TVs with DLNA show up here too. If yours does not, turn on content sharing (DLNA or Smart Share) in its network settings.';

  @override
  String get castDetails => 'Details from the TV';

  @override
  String get castViaPhone =>
      'The stream passes through your phone to this TV, so keep the phone on Wi-Fi.';

  @override
  String castConnectFailed(String name) {
    return 'Could not connect to $name.';
  }

  @override
  String castingOn(String name) {
    return 'Playing on $name';
  }

  @override
  String get castStop => 'Back to the phone';

  @override
  String castLost(String name) {
    return '$name is no longer connected.';
  }

  @override
  String get castVolume => 'TV volume';

  @override
  String get castFailedHint =>
      'The TV could not open this stream. Try it on the phone.';

  @override
  String get close => 'Close';

  @override
  String get sleepTimer => 'Sleep timer';

  @override
  String sleepMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes',
      one: '$count minute',
    );
    return '$_temp0';
  }

  @override
  String get sleepNote => 'The station stops when the time is up.';

  @override
  String get sleepStart => 'Start timer';

  @override
  String get sleepOff => 'Turn off timer';
}
