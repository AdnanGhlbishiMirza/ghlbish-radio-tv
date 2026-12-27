import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'data/names.dart';
import 'data/online_directory.dart';
import 'data/station_filter.dart';
import 'data/station_importer.dart';
import 'data/station_store.dart';
import 'l10n/app_localizations.dart';
import 'models/favorite_list.dart';
import 'models/station.dart';
import 'player/live_player.dart';

enum AppTab { tv, radio, favorites }

/// What the radio tab is showing.
sealed class RadioSource {
  const RadioSource();
}

class MyRadios extends RadioSource {
  const MyRadios();
}

class QuranRadios extends RadioSource {
  const QuranRadios();
}

class CountryRadios extends RadioSource {
  const CountryRadios(this.code);
  final String code;
}

class RadioSearch extends RadioSource {
  const RadioSearch(this.query);
  final String query;
}

typedef Message = String Function(Strings t);

class AppState extends ChangeNotifier {
  AppState._(this.names, this._store, this._bundled, this.directory, this.player) {
    player.addListener(_onPlayer);
    player.onTvLost = (name) => messages.add((t) => t.castLost(name));
  }

  static Future<AppState> load({
    required StationStore store,
    required LivePlayer player,
    http.Client? client,
  }) async {
    final names = await Names.load();
    final state = AppState._(names, store, await StationStore.bundled(), OnlineDirectory(names, client: client), player);
    state._mine = state._withLogos(await store.stations('mine'));
    state._hidden = await store.ids('hidden');
    state.favoriteLists = [for (final l in await store.favoriteLists()) l.holding(state._asShipped(l.stations))];
    state.lastRadio = state._asShipped(await store.stations('last')).firstOrNull;
    final settings = await store.settings();
    final code = settings['language'] as String?;
    if (code != null) state.locale = Locale(code);
    state.themeMode = ThemeMode.values.asNameMap()[settings['theme']] ?? ThemeMode.system;
    state.sleepMinutes = settings['sleepMinutes'] as int? ?? state.sleepMinutes;
    state._refreshLibrary();
    return state;
  }

  final Names names;
  final StationStore _store;
  final List<Station> _bundled;
  late final _logos = {
    for (final s in _bundled)
      if (s.logo.isNotEmpty)
        for (final url in s.urls) url: s.logo,
  };
  final OnlineDirectory directory;
  final LivePlayer player;

  /// Null follows the phone's language.
  Locale? locale;
  ThemeMode themeMode = ThemeMode.system;

  /// The length last chosen for the sleep timer.
  int sleepMinutes = 30;

  /// Added, imported or edited stations. One with a bundled station's id replaces it.
  List<Station> _mine = const [];

  /// Bundled stations the user deleted.
  Set<String> _hidden = const {};

  /// The user's favourite lists in their order; there is always at least one.
  List<FavoriteList> favoriteLists = const [];
  String? _openList;

  /// What the car plays when asked to just play.
  Station? lastRadio;

  /// The user's own list: [_mine] plus the untouched bundled stations.
  List<Station> library = const [];
  Set<String> _libraryIds = const {};

  final filters = {for (final tab in AppTab.values) tab: const StationFilter()};
  RadioSource radioSource = const MyRadios();

  /// Null while loading.
  List<Station>? online;
  bool onlineFailed = false;
  bool importing = false;
  final messages = StreamController<Message>.broadcast();
  int _onlineRequest = 0;

  void _onPlayer() {
    final playing = player.current;
    if (playing != null && playing.kind == Kind.radio && player.status == PlayStatus.playing && playing.id != lastRadio?.id) {
      _setLastRadio(playing);
    }
    notifyListeners();
  }

  void _setLastRadio(Station? station) {
    lastRadio = station;
    unawaited(_store.saveStations('last', [?station]));
  }

  void setLocale(Locale? value) {
    locale = value;
    _saveSettings();
  }

  void setThemeMode(ThemeMode value) {
    themeMode = value;
    _saveSettings();
  }

  void startSleepTimer(int minutes) {
    sleepMinutes = minutes;
    player.setSleepTimer(Duration(minutes: minutes));
    _saveSettings();
  }

  void _saveSettings() {
    unawaited(_store.saveSettings({'language': ?locale?.languageCode, 'theme': themeMode.name, 'sleepMinutes': sleepMinutes}));
    notifyListeners();
  }

  void setFilter(AppTab tab, StationFilter filter) {
    filters[tab] = filter;
    notifyListeners();
  }

  /// The favourite list on screen.
  FavoriteList get openList => favoriteLists.firstWhere((l) => l.id == _openList, orElse: () => favoriteLists.first);

  bool isFavorite(Station s) => favoriteLists.any((l) => l.has(s));
  bool isInLibrary(Station s) => _libraryIds.contains(s.id);

  void showList(String id) {
    if (id == openList.id) return;
    _openList = id;
    // Filters from one list rarely fit the next one.
    filters[AppTab.favorites] = filters[AppTab.favorites]!.cleared();
    notifyListeners();
  }

  void setInList(String id, Station station, bool on) => _setLists([
    for (final l in favoriteLists)
      if (l.id == id && l.has(station) != on)
        l.holding(on ? [...l.stations, station] : _without(l.stations, station))
      else
        l,
  ]);

  /// Makes a list and opens it.
  void addList(String name, {Station? first}) {
    final id = 'list${DateTime.now().microsecondsSinceEpoch}';
    _setLists([...favoriteLists, FavoriteList(id: id, name: name, stations: [?first])]);
    showList(id);
  }

  void renameList(String id, String name) =>
      _setLists([for (final l in favoriteLists) l.id == id ? l.named(name) : l]);

  void deleteList(String id) {
    if (favoriteLists.length > 1) _setLists([for (final l in favoriteLists) if (l.id != id) l]);
  }

  void moveList(int from, int to) {
    final lists = [...favoriteLists];
    lists.insert(to, lists.removeAt(from));
    _setLists(lists);
  }

  /// Adds a station, or replaces the one with the same id.
  void saveStation(Station station) {
    _setHidden({..._hidden}..remove(station.id));
    _setMine([station, ..._mine.where((s) => s.id != station.id)]);
    if (isFavorite(station)) {
      _setLists([
        for (final l in favoriteLists) l.holding([for (final s in l.stations) s.id == station.id ? station : s]),
      ]);
    }
    if (station.id == lastRadio?.id) _setLastRadio(station);
    unawaited(player.replace(station));
  }

  void deleteStation(Station station) {
    // Also the bundled twin of an imported station, or it would appear in its place.
    final gone = {for (final s in _bundled) if (s.id == station.id || _sameStream(s, station)) s.id};
    if (gone.isNotEmpty) _setHidden({..._hidden, ...gone});
    _setMine(_mine.where((s) => s.id != station.id).toList());
    if (isFavorite(station)) {
      _setLists([for (final l in favoriteLists) l.holding(_without(l.stations, station))]);
    }
    if (lastRadio?.id == station.id) _setLastRadio(null);
    if (player.current?.id == station.id) unawaited(player.stop());
    player.forget(station.id);
  }

  /// Brings back bundled stations as shipped; added and imported ones stay.
  void restoreBundled() {
    final ids = {for (final s in _bundled) s.id};
    _setHidden({});
    _setMine(_mine.where((s) => !ids.contains(s.id)).toList());
    messages.add((t) => t.restored);
  }

  Future<void> importFrom(Future<List<int>> Function() read, Kind? kind) async {
    if (importing) return;
    importing = true;
    notifyListeners();
    try {
      final found = StationImporter(names).parse(Uint8List.fromList(await read()), forced: kind);
      final known = {for (final s in library) ...s.urls};
      final fresh = found.where((s) => !_libraryIds.contains(s.id) && !known.contains(s.urls.first)).toList();
      _setMine([...fresh, ..._mine]);
      final tv = fresh.where((s) => s.kind == Kind.tv).length;
      messages.add((t) => t.imported(tv, fresh.length - tv, found.length - fresh.length));
    } on ImportException catch (e) {
      messages.add((t) => switch (e.problem) {
        ImportProblem.empty => t.errorEmpty,
        ImportProblem.unknownFormat => t.errorFormat,
        ImportProblem.oldExcel => t.errorOldExcel,
        ImportProblem.brokenExcel => t.errorBrokenExcel,
        ImportProblem.tooLarge => t.errorTooLarge,
      });
    } on Exception {
      messages.add((t) => t.errorOpen);
    } finally {
      importing = false;
      notifyListeners();
    }
  }

  Future<void> showRadio(RadioSource source) async {
    final request = ++_onlineRequest;
    radioSource = source;
    online = null;
    onlineFailed = false;
    // Filters from one list rarely fit the next one.
    filters[AppTab.radio] = filters[AppTab.radio]!.cleared();
    notifyListeners();
    try {
      final result = switch (source) {
        MyRadios() => const <Station>[],
        QuranRadios() => await directory.quranRadios(names.ui),
        CountryRadios(:final code) => await directory.radiosOf(code),
        RadioSearch(:final query) => await directory.radiosNamed(query),
      };
      if (request == _onlineRequest) online = _withLogos(result);
    } on Exception {
      if (request == _onlineRequest) onlineFailed = true;
    }
    if (request == _onlineRequest) notifyListeners();
  }

  /// Saved copies of bundled stations take the links this version ships, unless the user edited them.
  List<Station> _asShipped(List<Station> saved) {
    final shipped = {for (final s in _bundled) s.id: s};
    for (final s in _mine) {
      shipped.remove(s.id);
    }
    return _withLogos([for (final s in saved) shipped[s.id] ?? s]);
  }

  /// Gives stations that came without a logo the one the app ships for the same stream.
  List<Station> _withLogos(List<Station> list) => [
    for (final s in list)
      if (s.logo.isEmpty && _logos[s.urls.first] != null) s.withLogo(_logos[s.urls.first]!) else s,
  ];

  void _setMine(List<Station> list) {
    _mine = _withLogos(list);
    _refreshLibrary();
    unawaited(_store.saveStations('mine', list));
    notifyListeners();
  }

  void _setHidden(Set<String> ids) {
    _hidden = ids;
    unawaited(_store.saveIds('hidden', ids));
  }

  static List<Station> _without(List<Station> list, Station station) =>
      [for (final s in list) if (s.id != station.id) s];

  void _setLists(List<FavoriteList> lists) {
    favoriteLists = lists;
    unawaited(_store.saveFavoriteLists(lists));
    notifyListeners();
  }

  /// Whether the user added or imported a station that also ships with the app.
  static bool _sameStream(Station bundled, Station own) =>
      own.id.startsWith('custom:') && bundled.urls.contains(own.urls.first);

  void _refreshLibrary() {
    final replaced = {
      for (final s in _mine) s.id,
      for (final b in _bundled) if (_mine.any((s) => _sameStream(b, s))) b.id,
    };
    library = [..._mine, ..._bundled.where((s) => !replaced.contains(s.id) && !_hidden.contains(s.id))];
    _libraryIds = {for (final s in library) s.id};
  }
}
