import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import '../models/favorite_list.dart';
import '../models/station.dart';

/// Bundled channels plus everything the user changed, kept as JSON files on the phone.
class StationStore {
  StationStore(this._folder);
  final Directory _folder;
  Future<void> _lastWrite = Future.value();

  static Future<List<Station>> bundled() async => _stations(jsonDecode(await rootBundle.loadString('assets/channels.json')));

  Future<List<Station>> stations(String key) async => _stations(await _read(key) ?? const []);
  Future<void> saveStations(String key, List<Station> list) => _write(key, [for (final s in list) s.toJson()]);

  /// Until version 1.5 there was a single list, in "favorites". It becomes the first one.
  Future<List<FavoriteList>> favoriteLists() async {
    final saved = (await _read('favorite_lists') as List?) ?? const [];
    if (saved.isEmpty) return [FavoriteList(id: 'favorites', stations: await stations('favorites'))];
    return [for (final j in saved) FavoriteList.fromJson(j as Map<String, dynamic>)];
  }

  Future<void> saveFavoriteLists(List<FavoriteList> lists) => _write('favorite_lists', [for (final l in lists) l.toJson()]);

  Future<Set<String>> ids(String key) async => ((await _read(key) as List?) ?? const []).cast<String>().toSet();
  Future<void> saveIds(String key, Set<String> ids) => _write(key, ids.toList());

  Future<Map<String, dynamic>> settings() async => (await _read('settings') as Map<String, dynamic>?) ?? {};
  Future<void> saveSettings(Map<String, dynamic> settings) => _write('settings', settings);

  static List<Station> _stations(Object? json) =>
      [for (final j in json! as List) Station.fromJson(j as Map<String, dynamic>)];

  File _file(String key) => File('${_folder.path}/$key.json');

  Future<Object?> _read(String key) async {
    final file = _file(key);
    return await file.exists() ? jsonDecode(await file.readAsString()) : null;
  }

  /// Writes run one after another, each through a temporary file, so a crash
  /// midway never leaves half a list behind.
  Future<void> _write(String key, Object value) {
    final text = jsonEncode(value);
    return _lastWrite = _lastWrite.catchError((_) {}).then((_) async {
      final temp = File('${_folder.path}/$key.tmp');
      await temp.writeAsString(text, flush: true);
      await temp.rename(_file(key).path);
    });
  }
}
