import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart' show Locale, WidgetsBinding, basicLocaleListResolution;

import '../app_state.dart';
import '../data/names.dart';
import '../data/station_filter.dart';
import '../l10n/app_localizations.dart';
import '../models/station.dart';
import '../ui/labels.dart';

const _package = 'app.bathmubashir.live_player';

/// A shipped logo as Android's car screen and notification can read it (LogoProvider.kt).
Uri? androidLogo(String logo) =>
    logo.startsWith('assets/logos/') ? Uri.parse('content://$_package.logos/${logo.split('/').last}') : null;

/// The radio stations as folders, for Android Auto. TV is left out: cars only take audio.
///
/// A station's id names the folder it was picked from, so that previous and next stay in it.
class CarMenu {
  CarMenu(this._state) {
    _state.player.describe = (s) {
      final t = _strings;
      return (_state.names.title(s), _state.summary(t, s), t.statusFailed);
    };
  }

  final AppState _state;

  static const _favorites = 'favorites', _all = 'all', _found = 'found';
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
        _folder(_favorites, t.tabFavorites, 'ic_car_favorite'),
        for (final f in _fields) _folder(f.name, t.field(f), 'ic_car_${f.name}'),
      ];
    }
    if (id == AudioService.recentRootId) {
      return [if (_state.lastRadio case final last?) _item(t, _all, last)];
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
    final favorites = _radiosIn(_state.favorites);
    final radios = _radios;
    final station = _state.lastRadio ?? favorites.firstOrNull ?? radios.firstOrNull;
    if (station == null) return;
    await _state.player.play(station, among: favorites.any((s) => s.id == station.id) ? favorites : radios);
  }

  List<Station> _stations(String folder) {
    if (folder == _favorites) return _radiosIn(_state.favorites);
    final cut = folder.indexOf(':');
    if (cut < 0) return _radios;
    final key = folder.substring(0, cut), value = Uri.decodeComponent(folder.substring(cut + 1));
    if (key == _found) return _matches(value);
    final field = Field.values.byName(key);
    return [for (final s in _radios) if (field.of(s) == value) s];
  }

  List<Station> _matches(String query) =>
      normalize(query).isEmpty ? const [] : StationFilter(query: query).apply(_radios);

  static MediaItem _folder(String id, String title, String? icon, {String? subtitle}) => MediaItem(
    id: id,
    title: title,
    displayTitle: title,
    displaySubtitle: subtitle,
    playable: false,
    artUri: icon == null ? null : _drawable(icon),
  );

  MediaItem _item(Strings t, String folder, Station s) => MediaItem(
    id: '$folder|${s.id}',
    title: _state.names.title(s),
    displayTitle: _state.names.title(s),
    displaySubtitle: _state.summary(t, s),
    artUri: androidLogo(s.logo) ?? _drawable('ic_car_radio'),
  );

  static Uri _drawable(String name) => Uri.parse('android.resource://$_package/drawable/$name');
}
