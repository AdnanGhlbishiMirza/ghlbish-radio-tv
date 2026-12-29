import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart' show Locale, WidgetsBinding, basicLocaleListResolution;

import '../app_state.dart';
import '../data/names.dart';
import '../data/station_filter.dart';
import '../l10n/app_localizations.dart';
import '../models/station.dart';
import '../ui/labels.dart';

const _package = 'app.bathmubashir.live_player';

// Hints for how a car draws a page; the names and values of androidx.media.utils.MediaConstants.
const _playableStyle = 'android.media.browse.CONTENT_STYLE_PLAYABLE_HINT', _list = 1, _grid = 2;
const _heading = 'android.media.browse.CONTENT_STYLE_GROUP_TITLE_HINT';

/// What the car is told before it asks for any page.
const carExtras = {'android.media.browse.SEARCH_SUPPORTED': true, _playableStyle: _list};

/// A shipped logo as Android's car screen and notification can read it (LogoProvider.kt).
Uri? androidLogo(String logo) =>
    logo.startsWith('assets/logos/') ? Uri.parse('content://$_package.logos/${logo.split('/').last}') : null;

/// The radio stations as folders, for Android Auto. TV is left out: cars only take audio.
///
/// The first folder works like the preset buttons of a car radio: the stations of every
/// favourite list as large buttons, one list after another.
///
/// A station's id names the folder it was picked from, so that previous and next stay in it.
class CarMenu {
  /// [onFavorites] is called when the favourite buttons are out of date.
  CarMenu(this._state, {void Function()? onFavorites}) {
    var shown = _state.favoriteLists;
    _state.addListener(() {
      if (identical(shown, _state.favoriteLists)) return;
      shown = _state.favoriteLists;
      onFavorites?.call();
    });
    _state.player.describe = (s) {
      final t = _strings;
      return (_state.names.title(s), _state.summary(t, s), _state.player.tv == null ? t.statusFailed : t.castFailedHint);
    };
  }

  final AppState _state;

  static const favorites = 'favorites', _preset = 'preset', _all = 'all', _found = 'found';
  static const _fields = [Field.country, Field.language, Field.category];

  /// The interface language, also when the car started the app and no screen was ever drawn.
  Strings get _strings {
    final locale = _state.locale ??
        basicLocaleListResolution(WidgetsBinding.instance.platformDispatcher.locales, Strings.supportedLocales);
    _state.names.ui = locale.languageCode;
    return lookupStrings(Locale(locale.languageCode));
  }

  List<Station> get _radios => _radiosIn(_state.library);

  static List<Station> _radiosIn(List<Station> list) => [for (final s in list) if (s.kind == Kind.radio) s];

  List<MediaItem> children(String id) {
    final t = _strings;
    if (id == AudioService.browsableRootId) {
      return [
        _folder(favorites, t.tabFavorites, 'ic_car_favorite', extras: const {_playableStyle: _grid}),
        for (final f in _fields) _folder(f.name, t.field(f), 'ic_car_${f.name}'),
      ];
    }
    if (id == AudioService.recentRootId) {
      return [if (_state.lastRadio case final last?) _item(t, _all, last)];
    }
    if (id == favorites) {
      final lists = _state.favoriteLists;
      return [
        for (final l in lists)
          for (final s in _radiosIn(l.stations))
            _item(
              t, '$_preset:${Uri.encodeComponent(l.id)}', s, //
              extras: lists.length > 1 ? {_heading: t.listTitle(l)} : null,
            ),
      ];
    }
    for (final f in _fields) {
      if (id == f.name) {
        String label(Field f, String v) => _state.label(t, f, v);
        final radios = _radios;
        return [
          for (final value in const StationFilter().options(f, radios, label))
            _folder(
              '${f.name}:${Uri.encodeComponent(value)}', label(f, value), null, //
              subtitle: '${radios.where((s) => f.of(s) == value).length}',
            ),
        ];
      }
    }
    return [for (final s in _stations(id)) _item(t, id, s)];
  }

  List<MediaItem> search(String query) {
    final t = _strings;
    return [for (final s in _matches(query)) _item(t, '$_found:${Uri.encodeComponent(query)}', s)];
  }

  Future<void> play(String mediaId) async {
    final cut = mediaId.indexOf('|');
    final folder = cut < 0 ? _all : mediaId.substring(0, cut);
    final id = mediaId.substring(cut + 1);
    final among = _stations(folder);
    // The last station may have come from an online directory and not be in the user's list.
    final station = [...among, ..._radios, ?_state.lastRadio].where((s) => s.id == id).firstOrNull;
    if (station != null) await _state.player.play(station, among: among);
  }

  /// "Play …" spoken in the car. Without a name, or with an unknown one, the last station comes back.
  Future<void> playSearch(String query) async {
    final found = _matches(query);
    if (found.isEmpty) return playLast();
    await _state.player.play(found.first, among: found.length > 1 ? found : _radios);
  }

  Future<void> playLast() async {
    final lists = [for (final l in _state.favoriteLists) _radiosIn(l.stations)];
    final radios = _radios;
    final station = _state.lastRadio ?? lists.expand((l) => l).firstOrNull ?? radios.firstOrNull;
    if (station == null) return;
    final list = lists.where((l) => l.any((s) => s.id == station.id)).firstOrNull;
    await _state.player.play(station, among: list ?? radios);
  }

  List<Station> _stations(String folder) {
    final cut = folder.indexOf(':');
    if (cut < 0) return _radios;
    final key = folder.substring(0, cut), value = Uri.decodeComponent(folder.substring(cut + 1));
    if (key == _found) return _matches(value);
    if (key == _preset) {
      return [for (final l in _state.favoriteLists) if (l.id == value) ..._radiosIn(l.stations)];
    }
    final field = Field.values.byName(key);
    return [for (final s in _radios) if (field.of(s) == value) s];
  }

  List<Station> _matches(String query) =>
      normalize(query).isEmpty ? const [] : StationFilter(query: query).apply(_radios);

  static MediaItem _folder(String id, String title, String? icon, {String? subtitle, Map<String, dynamic>? extras}) => MediaItem(
    id: id,
    title: title,
    displayTitle: title,
    displaySubtitle: subtitle,
    playable: false,
    artUri: icon == null ? null : _drawable(icon),
    extras: extras,
  );

  MediaItem _item(Strings t, String folder, Station s, {Map<String, dynamic>? extras}) => MediaItem(
    id: '$folder|${s.id}',
    title: _state.names.title(s),
    displayTitle: _state.names.title(s),
    displaySubtitle: _state.summary(t, s),
    artUri: androidLogo(s.logo) ?? _drawable('ic_car_radio'),
    extras: extras,
  );

  static Uri _drawable(String name) => Uri.parse('android.resource://$_package/drawable/$name');
}
