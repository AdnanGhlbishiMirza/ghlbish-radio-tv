import 'station.dart';

/// One of the user's favourite lists. A station can be in any number of them.
class FavoriteList {
  const FavoriteList({required this.id, this.name = '', this.stations = const []});

  factory FavoriteList.fromJson(Map<String, dynamic> j) => FavoriteList(
    id: j['id'] as String,
    name: j['name'] as String? ?? '',
    stations: [for (final s in j['stations'] as List) Station.fromJson(s as Map<String, dynamic>)],
  );

  final String id;

  /// Empty for the list the app starts with, until the user names it: it is then
  /// called "Favorites" in the interface language.
  final String name;
  final List<Station> stations;

  bool has(Station station) => stations.any((s) => s.id == station.id);

  FavoriteList named(String name) => FavoriteList(id: id, name: name, stations: stations);
  FavoriteList holding(List<Station> stations) => FavoriteList(id: id, name: name, stations: stations);

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'stations': [for (final s in stations) s.toJson()]};
}
