import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_ckb.dart';
import 'app_localizations_en.dart';
import 'app_localizations_ku.dart';
import 'app_localizations_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of Strings
/// returned by `Strings.of(context)`.
///
/// Applications need to include `Strings.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: Strings.localizationsDelegates,
///   supportedLocales: Strings.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the Strings.supportedLocales
/// property.
abstract class Strings {
  Strings(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static Strings of(BuildContext context) {
    return Localizations.of<Strings>(context, Strings)!;
  }

  static const LocalizationsDelegate<Strings> delegate = _StringsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('ckb'),
    Locale('en'),
    Locale('ku'),
    Locale('tr'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Ghlbish Radio & TV'**
  String get appTitle;

  /// No description provided for @tabTv.
  ///
  /// In en, this message translates to:
  /// **'TV'**
  String get tabTv;

  /// No description provided for @tabRadio.
  ///
  /// In en, this message translates to:
  /// **'Radio'**
  String get tabRadio;

  /// No description provided for @tabFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get tabFavorites;

  /// No description provided for @kindTv.
  ///
  /// In en, this message translates to:
  /// **'TV'**
  String get kindTv;

  /// No description provided for @kindRadio.
  ///
  /// In en, this message translates to:
  /// **'Radio'**
  String get kindRadio;

  /// No description provided for @searchTv.
  ///
  /// In en, this message translates to:
  /// **'Search channels'**
  String get searchTv;

  /// No description provided for @searchRadio.
  ///
  /// In en, this message translates to:
  /// **'Search radio stations'**
  String get searchRadio;

  /// No description provided for @clearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearch;

  /// No description provided for @searchOnline.
  ///
  /// In en, this message translates to:
  /// **'Search online for “{query}”'**
  String searchOnline(String query);

  /// No description provided for @favoritesEmpty.
  ///
  /// In en, this message translates to:
  /// **'Tap the heart next to a channel or station to keep it here.'**
  String get favoritesEmpty;

  /// No description provided for @noResults.
  ///
  /// In en, this message translates to:
  /// **'No results.'**
  String get noResults;

  /// No description provided for @fieldCountry.
  ///
  /// In en, this message translates to:
  /// **'Country'**
  String get fieldCountry;

  /// No description provided for @fieldCity.
  ///
  /// In en, this message translates to:
  /// **'City'**
  String get fieldCity;

  /// No description provided for @fieldLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get fieldLanguage;

  /// No description provided for @fieldCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get fieldCategory;

  /// No description provided for @fieldName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get fieldName;

  /// No description provided for @unknown.
  ///
  /// In en, this message translates to:
  /// **'Not specified'**
  String get unknown;

  /// No description provided for @arrangedBy.
  ///
  /// In en, this message translates to:
  /// **'Sort: {field}'**
  String arrangedBy(String field);

  /// No description provided for @arrangeTitle.
  ///
  /// In en, this message translates to:
  /// **'Sort the list by'**
  String get arrangeTitle;

  /// No description provided for @sourceMine.
  ///
  /// In en, this message translates to:
  /// **'My list'**
  String get sourceMine;

  /// No description provided for @sourceDirectory.
  ///
  /// In en, this message translates to:
  /// **'World directory'**
  String get sourceDirectory;

  /// No description provided for @sourceQuran.
  ///
  /// In en, this message translates to:
  /// **'Quran radios'**
  String get sourceQuran;

  /// No description provided for @chooseCountry.
  ///
  /// In en, this message translates to:
  /// **'Choose a country'**
  String get chooseCountry;

  /// No description provided for @loadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the list. Check your internet connection.'**
  String get loadFailed;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @saveToMine.
  ///
  /// In en, this message translates to:
  /// **'Save to my list'**
  String get saveToMine;

  /// No description provided for @optionsFor.
  ///
  /// In en, this message translates to:
  /// **'Options for {name}'**
  String optionsFor(String name);

  /// No description provided for @favoriteAdd.
  ///
  /// In en, this message translates to:
  /// **'Add {name} to favorites'**
  String favoriteAdd(String name);

  /// No description provided for @favoriteRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove {name} from favorites'**
  String favoriteRemove(String name);

  /// No description provided for @addOrImport.
  ///
  /// In en, this message translates to:
  /// **'Add or import stations'**
  String get addOrImport;

  /// No description provided for @addStation.
  ///
  /// In en, this message translates to:
  /// **'Add a station'**
  String get addStation;

  /// No description provided for @editStation.
  ///
  /// In en, this message translates to:
  /// **'Edit station'**
  String get editStation;

  /// No description provided for @importFile.
  ///
  /// In en, this message translates to:
  /// **'Import from M3U or Excel file'**
  String get importFile;

  /// No description provided for @importLink.
  ///
  /// In en, this message translates to:
  /// **'Import from a link'**
  String get importLink;

  /// No description provided for @importTitle.
  ///
  /// In en, this message translates to:
  /// **'Import stations'**
  String get importTitle;

  /// No description provided for @importAction.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get importAction;

  /// No description provided for @importUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'Link to an M3U list or Excel file'**
  String get importUrlLabel;

  /// No description provided for @importKind.
  ///
  /// In en, this message translates to:
  /// **'What does the list contain?'**
  String get importKind;

  /// No description provided for @kindAuto.
  ///
  /// In en, this message translates to:
  /// **'Detect'**
  String get kindAuto;

  /// No description provided for @restore.
  ///
  /// In en, this message translates to:
  /// **'Restore original channels'**
  String get restore;

  /// No description provided for @restored.
  ///
  /// In en, this message translates to:
  /// **'The original channels are back.'**
  String get restored;

  /// No description provided for @imported.
  ///
  /// In en, this message translates to:
  /// **'Added — TV: {tv}, radio: {radio}. Duplicates skipped: {skipped}.'**
  String imported(int tv, int radio, int skipped);

  /// No description provided for @errorOpen.
  ///
  /// In en, this message translates to:
  /// **'Could not open the file or link.'**
  String get errorOpen;

  /// No description provided for @errorEmpty.
  ///
  /// In en, this message translates to:
  /// **'No stations were found in the file.'**
  String get errorEmpty;

  /// No description provided for @errorFormat.
  ///
  /// In en, this message translates to:
  /// **'File not recognised. It must be an M3U list, or a table whose first row has “Name” and “URL”.'**
  String get errorFormat;

  /// No description provided for @errorOldExcel.
  ///
  /// In en, this message translates to:
  /// **'This is an old Excel file (xls). Save it as xlsx and try again.'**
  String get errorOldExcel;

  /// No description provided for @errorBrokenExcel.
  ///
  /// In en, this message translates to:
  /// **'The Excel file could not be read.'**
  String get errorBrokenExcel;

  /// No description provided for @errorTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The file is too large.'**
  String get errorTooLarge;

  /// No description provided for @logoLink.
  ///
  /// In en, this message translates to:
  /// **'Logo link (optional)'**
  String get logoLink;

  /// No description provided for @streamLinks.
  ///
  /// In en, this message translates to:
  /// **'Stream link'**
  String get streamLinks;

  /// No description provided for @chooseField.
  ///
  /// In en, this message translates to:
  /// **'Choose {field}'**
  String chooseField(String field);

  /// No description provided for @clearFilter.
  ///
  /// In en, this message translates to:
  /// **'Clear {field} filter'**
  String clearFilter(String field);

  /// No description provided for @statusLoading.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get statusLoading;

  /// No description provided for @statusPlaying.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get statusPlaying;

  /// No description provided for @statusPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get statusPaused;

  /// No description provided for @statusFailed.
  ///
  /// In en, this message translates to:
  /// **'This stream is not available right now'**
  String get statusFailed;

  /// No description provided for @failedHint.
  ///
  /// In en, this message translates to:
  /// **'The stream is off the air, or blocked in your country.'**
  String get failedHint;

  /// No description provided for @play.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get play;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @stop.
  ///
  /// In en, this message translates to:
  /// **'Stop and close'**
  String get stop;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back to the list'**
  String get back;

  /// No description provided for @fullscreen.
  ///
  /// In en, this message translates to:
  /// **'Full screen'**
  String get fullscreen;

  /// No description provided for @exitFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Exit full screen'**
  String get exitFullscreen;

  /// No description provided for @appTheme.
  ///
  /// In en, this message translates to:
  /// **'App theme'**
  String get appTheme;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'Same as phone'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @appLanguage.
  ///
  /// In en, this message translates to:
  /// **'App language'**
  String get appLanguage;

  /// No description provided for @systemLanguage.
  ///
  /// In en, this message translates to:
  /// **'Phone language'**
  String get systemLanguage;

  /// No description provided for @categoryGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get categoryGeneral;

  /// No description provided for @categoryNews.
  ///
  /// In en, this message translates to:
  /// **'News'**
  String get categoryNews;

  /// No description provided for @categoryEntertainment.
  ///
  /// In en, this message translates to:
  /// **'Entertainment'**
  String get categoryEntertainment;

  /// No description provided for @categoryQuran.
  ///
  /// In en, this message translates to:
  /// **'Quran'**
  String get categoryQuran;

  /// No description provided for @categoryReligious.
  ///
  /// In en, this message translates to:
  /// **'Religious'**
  String get categoryReligious;

  /// No description provided for @categorySports.
  ///
  /// In en, this message translates to:
  /// **'Sports'**
  String get categorySports;

  /// No description provided for @categoryKids.
  ///
  /// In en, this message translates to:
  /// **'Kids'**
  String get categoryKids;

  /// No description provided for @categoryMovies.
  ///
  /// In en, this message translates to:
  /// **'Movies & series'**
  String get categoryMovies;

  /// No description provided for @categoryDocumentary.
  ///
  /// In en, this message translates to:
  /// **'Documentary'**
  String get categoryDocumentary;

  /// No description provided for @categoryMusic.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get categoryMusic;

  /// No description provided for @categoryCulture.
  ///
  /// In en, this message translates to:
  /// **'Culture'**
  String get categoryCulture;

  /// No description provided for @categoryEducation.
  ///
  /// In en, this message translates to:
  /// **'Education'**
  String get categoryEducation;

  /// No description provided for @categoryBusiness.
  ///
  /// In en, this message translates to:
  /// **'Business'**
  String get categoryBusiness;

  /// No description provided for @streamLinksHelp.
  ///
  /// In en, this message translates to:
  /// **'Backup links can go on new lines.'**
  String get streamLinksHelp;

  /// No description provided for @previousStation.
  ///
  /// In en, this message translates to:
  /// **'Previous station'**
  String get previousStation;

  /// No description provided for @nextStation.
  ///
  /// In en, this message translates to:
  /// **'Next station'**
  String get nextStation;

  /// No description provided for @favoriteLists.
  ///
  /// In en, this message translates to:
  /// **'Favorite lists'**
  String get favoriteLists;

  /// No description provided for @listsFor.
  ///
  /// In en, this message translates to:
  /// **'Lists with {name}'**
  String listsFor(String name);

  /// No description provided for @newList.
  ///
  /// In en, this message translates to:
  /// **'New list'**
  String get newList;

  /// No description provided for @listName.
  ///
  /// In en, this message translates to:
  /// **'List name'**
  String get listName;

  /// No description provided for @listNameTaken.
  ///
  /// In en, this message translates to:
  /// **'You already have a list with this name.'**
  String get listNameTaken;

  /// No description provided for @renameList.
  ///
  /// In en, this message translates to:
  /// **'Rename list'**
  String get renameList;

  /// No description provided for @reorderLists.
  ///
  /// In en, this message translates to:
  /// **'Reorder lists'**
  String get reorderLists;

  /// No description provided for @deleteList.
  ///
  /// In en, this message translates to:
  /// **'Delete list'**
  String get deleteList;

  /// No description provided for @deleteListQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete “{name}”?'**
  String deleteListQuestion(String name);

  /// No description provided for @deleteListNote.
  ///
  /// In en, this message translates to:
  /// **'Its stations stay in the app and in your other lists.'**
  String get deleteListNote;

  /// No description provided for @chooseStations.
  ///
  /// In en, this message translates to:
  /// **'Choose stations'**
  String get chooseStations;

  /// No description provided for @searchStations.
  ///
  /// In en, this message translates to:
  /// **'Search channels and radio'**
  String get searchStations;

  /// No description provided for @listEmpty.
  ///
  /// In en, this message translates to:
  /// **'This list is empty. Choose its stations here, or tap the heart next to any station.'**
  String get listEmpty;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @castTo.
  ///
  /// In en, this message translates to:
  /// **'Play on TV'**
  String get castTo;

  /// No description provided for @castSearching.
  ///
  /// In en, this message translates to:
  /// **'Looking for TVs on your network…'**
  String get castSearching;

  /// No description provided for @castNone.
  ///
  /// In en, this message translates to:
  /// **'No TV found. Turn on a TV with Chromecast or Google TV, and connect the phone to the same Wi-Fi network.'**
  String get castNone;

  /// No description provided for @castNoneDlna.
  ///
  /// In en, this message translates to:
  /// **'LG and other TVs with DLNA show up here too. If yours does not, turn on content sharing (DLNA or Smart Share) in its network settings.'**
  String get castNoneDlna;

  /// No description provided for @castDetails.
  ///
  /// In en, this message translates to:
  /// **'Details from the TV'**
  String get castDetails;

  /// No description provided for @castViaPhone.
  ///
  /// In en, this message translates to:
  /// **'The stream passes through your phone to this TV, so keep the phone on Wi-Fi.'**
  String get castViaPhone;

  /// No description provided for @castConnectFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not connect to {name}.'**
  String castConnectFailed(String name);

  /// No description provided for @castingOn.
  ///
  /// In en, this message translates to:
  /// **'Playing on {name}'**
  String castingOn(String name);

  /// No description provided for @castStop.
  ///
  /// In en, this message translates to:
  /// **'Back to the phone'**
  String get castStop;

  /// No description provided for @castLost.
  ///
  /// In en, this message translates to:
  /// **'{name} is no longer connected.'**
  String castLost(String name);

  /// No description provided for @castVolume.
  ///
  /// In en, this message translates to:
  /// **'TV volume'**
  String get castVolume;

  /// No description provided for @castFailedHint.
  ///
  /// In en, this message translates to:
  /// **'The TV could not open this stream. Try it on the phone.'**
  String get castFailedHint;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @sleepTimer.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer'**
  String get sleepTimer;

  /// No description provided for @sleepMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} minute} other{{count} minutes}}'**
  String sleepMinutes(int count);

  /// No description provided for @sleepNote.
  ///
  /// In en, this message translates to:
  /// **'The station stops when the time is up.'**
  String get sleepNote;

  /// No description provided for @sleepStart.
  ///
  /// In en, this message translates to:
  /// **'Start timer'**
  String get sleepStart;

  /// No description provided for @sleepOff.
  ///
  /// In en, this message translates to:
  /// **'Turn off timer'**
  String get sleepOff;
}

class _StringsDelegate extends LocalizationsDelegate<Strings> {
  const _StringsDelegate();

  @override
  Future<Strings> load(Locale locale) {
    return SynchronousFuture<Strings>(lookupStrings(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'ckb', 'en', 'ku', 'tr'].contains(locale.languageCode);

  @override
  bool shouldReload(_StringsDelegate old) => false;
}

Strings lookupStrings(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return StringsAr();
    case 'ckb':
      return StringsCkb();
    case 'en':
      return StringsEn();
    case 'ku':
      return StringsKu();
    case 'tr':
      return StringsTr();
  }

  throw FlutterError(
    'Strings.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
