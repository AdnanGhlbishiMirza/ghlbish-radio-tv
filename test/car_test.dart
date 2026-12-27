import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:live_player/app_state.dart';
import 'package:live_player/data/station_store.dart';
import 'package:live_player/models/station.dart';
import 'package:live_player/player/car_menu.dart';
import 'package:live_player/player/live_player.dart';
import 'package:live_player/ui/labels.dart';
import 'package:material_ui/material_ui.dart' show Locale;

/// Without a media service nothing really plays, but [LivePlayer.current] shows what was chosen.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppState state;
  late CarMenu menu;
  late StationStore store;

  setUp(() async {
    store = StationStore(Directory.systemTemp.createTempSync());
    state = await AppState.load(store: store, player: LivePlayer(null));
    state.locale = const Locale('ar');
    menu = CarMenu(state);
  });

  List<Station> radios() => state.library.where((s) => s.kind == Kind.radio).toList();

  test('the first page is at most four folders, which is all a car shows', () {
    final root = menu.children(AudioService.browsableRootId);
    expect(root.map((i) => i.title), ['المفضلة', 'الدولة', 'اللغة', 'التصنيف']);
    expect(root.every((i) => i.playable == false && i.artUri != null), isTrue);
  });

  test('every radio is in one folder of each kind, and TV in none', () {
    for (final kind in ['country', 'language', 'category']) {
      final items = [for (final f in menu.children(kind)) ...menu.children(f.id)];
      expect(items.length, radios().length, reason: kind);
      expect(items.map((i) => i.id).toSet().length, items.length);
    }
  });

  test('a station picked in the car moves through its own folder', () async {
    final folder = menu.children('language').firstWhere((f) => f.title == 'الكردية');
    final items = menu.children(folder.id);
    expect(items.length, greaterThan(50));
    await menu.play(items.first.id);
    expect(state.player.current!.language, 'ku');
    await state.player.skip(-1);
    expect('${folder.id}|${state.player.current!.id}', items.last.id);
  });

  test('favorites hold only radio', () async {
    final tv = state.library.firstWhere((s) => s.kind == Kind.tv);
    state.setInList('favorites', tv, true);
    state.setInList('favorites', radios()[3], true);
    expect(menu.children('favorites').single.title, state.names.title(radios()[3]));
  });

  test('favorites are preset buttons under the name of their list, and next stays in that list', () async {
    var changes = 0;
    menu = CarMenu(state, onFavorites: () => changes++);
    final [a, b, c, ...] = radios();
    state.setInList('favorites', a, true);
    expect(changes, 1);
    expect(menu.children('favorites').single.extras, isNull, reason: 'one list needs no heading');
    state.addList('السيارة', first: a);
    state.setInList(state.openList.id, b, true);
    state.setInList(state.openList.id, c, true);
    state.addList('تلفزيون فقط', first: state.library.firstWhere((s) => s.kind == Kind.tv));
    final buttons = menu.children('favorites');
    expect(buttons.map((i) => i.extras!.values.single), ['المفضلة', 'السيارة', 'السيارة', 'السيارة']);
    expect(buttons.every((i) => i.playable ?? false), isTrue, reason: 'one tap plays');
    expect(buttons.map((i) => i.id).toSet(), hasLength(4), reason: 'a station in two lists has two buttons');
    await menu.play(buttons[1].id);
    expect(state.player.current!.id, a.id);
    await state.player.skip(-1);
    expect(state.player.current!.id, c.id);
  });

  test('spoken requests find a station in either script; an unknown one still plays', () async {
    final station = radios().firstWhere((s) => s.latin.isNotEmpty && s.language == 'ku');
    await menu.playSearch(station.latin);
    expect(state.player.current!.id, station.id);
    await menu.playSearch(station.name);
    expect(state.player.current!.id, station.id);
    await menu.playSearch('zzzz');
    expect(state.player.current, isNotNull);
    expect(menu.search(''), isEmpty);
  });

  test('a country typed by the user may contain any sign', () async {
    state.saveStation(const Station(id: 'x|y', name: 'N', kind: Kind.radio, urls: ['https://n.fm'], country: 'A|b: c%'));
    final folder = menu.children('country').firstWhere((f) => f.title == 'A|b: c%');
    await menu.play(menu.children(folder.id).single.id);
    expect(state.player.current!.id, 'x|y');
  });

  test('the last radio is remembered for the next drive', () async {
    final station = radios()[5];
    await state.player.play(station);
    state.player.status = PlayStatus.playing;
    state.player.showStreamText('something'); // Tells listeners.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final next = await AppState.load(store: store, player: LivePlayer(null));
    final car = CarMenu(next);
    expect(car.children(AudioService.recentRootId).single.id, 'all|${station.id}');
    await car.playLast();
    expect(next.player.current!.id, station.id);
    expect(next.player.canSkip, isTrue);
  });
}
