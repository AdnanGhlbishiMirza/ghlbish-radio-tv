import 'package:material_ui/material_ui.dart' show ThemeMode;

import '../app_state.dart';
import '../data/names.dart';
import '../data/station_filter.dart';
import '../l10n/app_localizations.dart';
import '../models/favorite_list.dart';
import '../models/station.dart';
import '../player/live_player.dart';

/// Interface languages by their own names. To add one: add its app_xx.arb file,
/// a column in assets/names.json, and a line here.
const uiLanguages = {
  'ar': 'العربية',
  'ckb': 'کوردی (سۆرانی)',
  'ku': 'Kurdî (Kurmancî)',
  'tr': 'Türkçe',
  'en': 'English',
};

extension StationTitles on Names {
  /// The station's name in the script of the interface, when it has one.
  String title(Station s) => s.latin.isEmpty || ui == 'ar' || ui == 'ckb' ? s.name : s.latin;
}

extension FieldLabels on Strings {
  String field(Field f) => switch (f) {
    Field.country => fieldCountry,
    Field.city => fieldCity,
    Field.language => fieldLanguage,
    Field.category => fieldCategory,
  };

  String listTitle(FavoriteList l) => l.name.isEmpty ? tabFavorites : l.name;

  String kind(Kind k) => k == Kind.tv ? kindTv : kindRadio;

  String theme(ThemeMode mode) => switch (mode) {
    ThemeMode.system => themeSystem,
    ThemeMode.light => themeLight,
    ThemeMode.dark => themeDark,
  };

  String status(PlayStatus s) => switch (s) {
    PlayStatus.idle => '',
    PlayStatus.loading => statusLoading,
    PlayStatus.playing => statusPlaying,
    PlayStatus.paused => statusPaused,
    PlayStatus.failed => statusFailed,
  };

  String category(String stored) => switch (stored) {
    'general' => categoryGeneral,
    'news' => categoryNews,
    'entertainment' => categoryEntertainment,
    'quran' => categoryQuran,
    'religious' => categoryReligious,
    'sports' => categorySports,
    'kids' => categoryKids,
    'movies' => categoryMovies,
    'documentary' => categoryDocumentary,
    'music' => categoryMusic,
    'culture' => categoryCulture,
    'education' => categoryEducation,
    'business' => categoryBusiness,
    _ => stored,
  };
}

extension StateLabels on AppState {
  /// A stored value as shown to the user.
  String label(Strings t, Field field, String value) => switch (field) {
    _ when value.isEmpty => t.unknown,
    Field.country => names.country(value),
    Field.city => names.city(value),
    Field.language => names.language(value),
    Field.category => t.category(value),
  };

  /// The line under a station's name.
  String summary(Strings t, Station s) => [
    for (final f in const [Field.category, Field.city, Field.country, Field.language])
      if (f.of(s).isNotEmpty) label(t, f, f.of(s)),
  ].join(' · ');
}
