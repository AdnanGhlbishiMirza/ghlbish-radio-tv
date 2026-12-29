import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:live_player/app_state.dart';
import 'package:live_player/cast/cast_session.dart';
import 'package:live_player/data/station_store.dart';
import 'package:live_player/l10n/app_localizations.dart';
import 'package:live_player/main.dart';
import 'package:live_player/models/station.dart';
import 'package:live_player/player/live_player.dart';
import 'package:live_player/ui/labels.dart';
import 'package:live_player/ui/station_lists.dart';
import 'package:live_player/ui/station_strip.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_tv.dart';

/// Set SHOTS to a folder to also save a picture of each screen there.
final shots = Platform.environment['SHOTS'];

Future<void> shoot(WidgetTester tester, String name) async {
  if (shots == null) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const Key('shot')));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$shots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

void main() {
  late AppState state;
  late Directory folder;

  setUpAll(() async {
    if (shots == null) return;
    Future<ByteData> font(String path) async => ByteData.sublistView(File(path).readAsBytesSync());
    await (FontLoader('Roboto')..addFont(font('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'))).load();
    final icons = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
    await (FontLoader('MaterialIcons')..addFont(font(icons))).load();
  });

  Future<void> start(WidgetTester tester, String language) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      folder = Directory.systemTemp.createTempSync();
      state = await AppState.load(store: StationStore(folder), player: LivePlayer(null));
    });
    state.locale = Locale(language);
    await tester.pumpWidget(RepaintBoundary(key: const Key('shot'), child: LiveApp(state)));
    await tester.pumpAndSettle();
  }

  for (final code in uiLanguages.keys) {
    testWidgets('opens in $code with the right direction and no overflow', (tester) async {
      await start(tester, code);
      final context = tester.element(find.byType(NavigationBar));
      expect(Directionality.of(context), code == 'ar' || code == 'ckb' ? TextDirection.rtl : TextDirection.ltr);
      final t = Strings.of(context);
      expect(find.text(t.searchTv), findsOneWidget);
      expect(find.textContaining('${state.names.country('IQ')} ('), findsNothing, reason: 'sorted by country, not first');
      await shoot(tester, 'tv_$code');
      await tester.tap(find.byTooltip(t.addOrImport));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.addStation));
      await tester.pumpAndSettle();
      expect(find.text(t.streamLinks), findsOneWidget);
      await shoot(tester, 'add_$code');
    });
  }

  testWidgets('filter by country and city, then search', (tester) async {
    await start(tester, 'ar');
    await tester.tap(find.text('الدولة').first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('العراق'), 100, scrollable: find.byType(Scrollable).last);
    await tester.ensureVisible(find.text('العراق').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('العراق').last);
    await tester.pumpAndSettle();
    expect(find.text('العراقية'), findsOneWidget);
    expect(find.text('الجزيرة'), findsNothing);
    await shoot(tester, 'filter_iraq');
    await tester.tap(find.text('المدينة').first);
    await tester.pumpAndSettle();
    await shoot(tester, 'pick_city');
    await tester.tap(find.text('أربيل').last);
    await tester.pumpAndSettle();
    expect(find.text('رووداو'), findsOneWidget);
    expect(find.text('العراقية'), findsNothing);
    await tester.enterText(find.byType(TextField), 'rudaw');
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsOneWidget);
  });

  testWidgets('edit a bundled station, delete it, restore it', (tester) async {
    await start(tester, 'en');
    await tester.enterText(find.byType(TextField), 'rudaw');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Options for Rudaw'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Name'), 'Rudaw HD');
    await tester.enterText(find.widgetWithText(TextField, 'City'), 'سلێمانی');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Rudaw HD'), findsWidgets);
    final edited = state.library.singleWhere((s) => s.name == 'Rudaw HD');
    expect((edited.city, edited.country), ('Sulaymaniyah', 'IQ'));
    state.deleteStation(edited);
    await tester.pumpAndSettle();
    expect(find.text('Rudaw HD'), findsNothing);
    state.restoreBundled();
    await tester.pump();
    expect(find.text('Rudaw'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 7));
  });

  testWidgets('import skips duplicates and says so', (tester) async {
    await start(tester, 'tr');
    final known = state.library.first.urls.first;
    const m3u = '#EXTM3U\n#EXTINF:-1 radio="true",Yeni\nhttps://n.tv/r\n#EXTINF:-1,Eski\n';
    await tester.runAsync(() => state.importFrom(() async => utf8.encode('$m3u$known'), null));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(state.library.first.name, 'Yeni');
    expect(state.library.first.kind, Kind.radio);
    expect(find.text('Eklendi: TV 0, radyo 1. Atlanan yinelenenler: 1.'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 7));
  });

  testWidgets('a station imported before it shipped with the app is listed once', (tester) async {
    await start(tester, 'en');
    final shipped = state.library.lastWhere((s) => s.logo.isNotEmpty);
    final count = state.library.length;
    int copies() => state.library.where((s) => s.urls.contains(shipped.urls.first)).length;
    final own = Station(id: 'custom:${shipped.urls.first}', name: 'Mine', kind: shipped.kind, urls: [shipped.urls.first]);
    state.saveStation(own);
    expect(state.library.first.logo, shipped.logo, reason: 'its copy shows the same logo');
    expect((copies(), state.library.length), (1, count));
    expect(state.library.first.name, 'Mine');
    state.deleteStation(own);
    expect(copies(), 0);
    state.restoreBundled();
    expect(copies(), 1);
    await tester.pumpAndSettle(const Duration(seconds: 7));
  });

  testWidgets('pick a TV, play on it, and come back', (tester) async {
    Future<void> tell(String method, Object arguments) => tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'app.bathmubashir/cast',
      const StandardMethodCodec().encodeMethodCall(MethodCall(method, arguments)),
      (_) {},
    );
    for (final code in uiLanguages.keys) {
      await start(tester, code);
      final t = Strings.of(tester.element(find.byType(NavigationBar)));
      await tester.tap(find.byTooltip(t.castTo));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(t.castSearching), findsOneWidget);
      await tester.pump(const Duration(seconds: 9));
      expect(find.textContaining(t.castNone), findsOneWidget);
      await shoot(tester, 'cast_none_$code');
      await tell('found', {'service': 'a', 'id': '1', 'name': 'Living room TV', 'model': 'Chromecast', 'host': '127.0.0.1', 'port': 1});
      await tester.pump();
      expect(find.text('Living room TV'), findsOneWidget);
      expect(find.textContaining(t.castNone), findsNothing);
      await shoot(tester, 'cast_found_$code');
      await tell('lost', 'a');
      await tester.pump();
      expect(find.text('Living room TV'), findsNothing);
      await tester.tap(find.text(t.close));
      await tester.pumpAndSettle();
    }

    late FakeTv tv;
    await tester.runAsync(() async {
      tv = await FakeTv.start();
      final device = CastDevice(id: '1', name: 'Living room TV', host: '127.0.0.1', port: tv.port);
      expect(await state.player.connectTv(device, through: CastSession(device, connector: Socket.connect)), isTrue);
    });
    final t = Strings.of(tester.element(find.byType(NavigationBar)));
    final channel = find.byType(ListTile).first;
    await tester.runAsync(() async {
      await tester.tap(channel);
      for (var i = 0; i < 100 && state.player.status != PlayStatus.playing; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
    expect(tv.loaded, hasLength(1));
    expect(find.text(t.castingOn('Living room TV')), findsWidgets);
    expect(find.byTooltip(t.fullscreen), findsNothing);
    await shoot(tester, 'cast_playing');
    await tester.tap(find.byTooltip(t.castTo));
    await tester.pumpAndSettle();
    await shoot(tester, 'cast_volume');
    await tester.runAsync(() async {
      tester.widget<Slider>(find.byType(Slider)).onChangeEnd!(0.8);
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    expect(tv.volume, 0.8);
    await tester.runAsync(() async {
      await state.player.stop();
      await tester.tap(find.text(t.castStop));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect((tv.running, state.player.tv), (false, null));
    await tester.runAsync(tv.close);
  });

  testWidgets('a favourite follows the new link of a bundled station unless the user edited it', (tester) async {
    await start(tester, 'ar');
    const old = Station(id: 'https://c2.radioboss.fm:8564/stream', name: 'راديو وار', kind: Kind.radio, urls: ['https://c2.radioboss.fm:8564/stream']);
    await tester.runAsync(() async {
      final store = StationStore(folder);
      await store.saveStations('favorites', [old]);
      await store.saveStations('last', [old]);
      var next = await AppState.load(store: store, player: LivePlayer(null));
      expect(next.openList.stations.single.urls, ['https://c4.radioboss.fm:8633/stream']);
      expect(next.lastRadio!.urls, ['https://c4.radioboss.fm:8633/stream']);
      expect(next.library.where((s) => s.latin == 'Waar Radio'), hasLength(1));

      await store.saveStations('mine', [old]);
      next = await AppState.load(store: store, player: LivePlayer(null));
      expect(next.openList.stations.single.urls, old.urls);
    });
  });

  testWidgets('theme follows the phone until the user picks one', (tester) async {
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await start(tester, 'ar');
    Brightness shown() => Theme.of(tester.element(find.byType(NavigationBar))).brightness;
    expect(shown(), Brightness.light);
    await shoot(tester, 'light_ar');
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(shown(), Brightness.dark);

    await tester.tap(find.byTooltip('سمة التطبيق'));
    await tester.pumpAndSettle();
    await shoot(tester, 'pick_theme');
    await tester.tap(find.text('فاتحة'));
    await tester.pumpAndSettle();
    expect(shown(), Brightness.light);
    await tester.tap(find.text('إذاعات').last);
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      for (final image in tester.widgetList<Image>(find.byType(Image))) {
        await precacheImage(image.image, tester.element(find.byType(NavigationBar)));
      }
    });
    await tester.pumpAndSettle();
    await shoot(tester, 'light_radio');
  });

  test('language and theme are remembered together', () async {
    final store = StationStore(Directory.systemTemp.createTempSync());
    final state = await AppState.load(store: store, player: LivePlayer(null));
    expect((state.themeMode, state.locale), (ThemeMode.system, null));
    state.setThemeMode(ThemeMode.light);
    state.setLocale(const Locale('ku'));
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final next = await AppState.load(store: store, player: LivePlayer(null));
    expect((next.themeMode, next.locale), (ThemeMode.light, const Locale('ku')));
  });

  testWidgets('a stream that cannot open ends in a clear message', (tester) async {
    await start(tester, 'ar');
    await tester.runAsync(() => state.player.play(state.library.firstWhere((s) => s.kind == Kind.radio)));
    await tester.pump();
    expect(state.player.status, PlayStatus.failed);
    expect(find.text('البث غير متاح الآن'), findsOneWidget);
    await shoot(tester, 'mini_failed');
    await tester.tap(find.text('البث غير متاح الآن'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('إعادة المحاولة'), findsOneWidget);
    await shoot(tester, 'radio_player');

    state.player.status = PlayStatus.playing;
    state.player.showStreamText('كاظم الساهر - أنا وليلى');
    await tester.pump();
    expect(find.text('كاظم الساهر - أنا وليلى'), findsOneWidget);
    await tester.runAsync(() => precacheImage(AssetImage(state.player.current!.logo), tester.element(find.byType(Image).first)));
    await tester.pump();
    await shoot(tester, 'now_playing');
    await tester.tap(find.byTooltip('رجوع إلى القائمة'));
    await tester.pump();
    expect(find.text('كاظم الساهر - أنا وليلى'), findsOneWidget, reason: 'also on the small player');
    await tester.runAsync(() => state.player.stop());
    await tester.pump();
    expect(state.player.nowPlaying, isNull);
  });

  testWidgets('next and previous buttons follow the list on screen', (tester) async {
    await start(tester, 'ar');
    await tester.tap(find.text('إذاعات').last);
    await tester.pumpAndSettle();
    final shown = [for (final e in tester.widgetList<StationTile>(find.byType(StationTile))) e.station];
    await tester.runAsync(() => state.player.play(shown[0]));
    await tester.pump();
    expect(find.byTooltip('المحطة التالية'), findsNothing, reason: 'it was not picked from a list');
    await tester.tap(find.byType(StationTile).first);
    await tester.pump();
    await tester.tap(find.byTooltip('المحطة التالية'));
    await tester.pump();
    expect(state.player.current!.id, shown[1].id);
    await shoot(tester, 'skip_mini');
    await tester.tap(find.text('البث غير متاح الآن'));
    await tester.pumpAndSettle();
    await shoot(tester, 'skip_radio');
    await tester.tap(find.byTooltip('المحطة السابقة'));
    await tester.pump();
    expect(state.player.current!.id, shown[0].id);
    final previous = tester.getCenter(find.byTooltip('المحطة السابقة'));
    expect(previous.dx, lessThan(tester.getCenter(find.byTooltip('المحطة التالية')).dx), reason: 'never mirrored');
    final tv = [for (final n in ['A', 'B']) Station(id: n, name: n, kind: Kind.tv, urls: const [])];
    await tester.runAsync(() => state.player.play(tv.first, among: tv));
    await tester.pump();
    await shoot(tester, 'skip_tv_failed');
    state.player.status = PlayStatus.paused;
    state.setFilter(AppTab.tv, state.filters[AppTab.tv]!);
    await tester.pump();
    await shoot(tester, 'skip_tv');
    expect(find.byTooltip('المحطة التالية'), findsOneWidget);
    await tester.runAsync(() => state.player.stop());
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  for (final code in uiLanguages.keys) {
    testWidgets('sleep timer in $code: choose, count down, stop', (tester) async {
      await start(tester, code);
      final t = Strings.of(tester.element(find.byType(NavigationBar)));
      await tester.runAsync(() => state.player.play(state.library.firstWhere((s) => s.kind == Kind.radio)));
      await tester.pump();
      await tester.tap(find.text(t.statusFailed));
      await tester.pumpAndSettle();
      Future<void> open() async {
        await tester.tap(find.byTooltip(t.sleepTimer));
        await tester.pumpAndSettle();
      }

      await open();
      expect(find.text(t.sleepMinutes(30)), findsOneWidget);
      expect(find.text(t.sleepOff), findsNothing);
      await tester.tap(find.text('90'));
      await tester.pumpAndSettle();
      expect(find.text(t.sleepMinutes(90)), findsOneWidget);
      await shoot(tester, 'sleep_$code');
      await tester.tap(find.text(t.sleepStart));
      await tester.pumpAndSettle();
      expect(state.player.sleepLeft!.inMinutes, inInclusiveRange(89, 90));
      await tester.pump(const Duration(minutes: 40));
      expect(find.textContaining(RegExp(r'^(49|50):')), findsOneWidget);
      await shoot(tester, 'sleep_player_$code');
      await open();
      expect(find.text(t.sleepMinutes(90)), findsOneWidget, reason: 'the last choice is offered again');
      await shoot(tester, 'sleep_running_$code');
      await tester.tap(find.text(t.sleepOff));
      await tester.pumpAndSettle();
      expect(state.player.sleepLeft, isNull);

      state.startSleepTimer(5);
      await tester.tap(find.byTooltip(t.back));
      await tester.pumpAndSettle();
      expect(find.textContaining(RegExp(r'^0[45]:')), findsOneWidget, reason: 'also on the small player');
      await shoot(tester, 'sleep_mini_$code');
      await tester.runAsync(() async {}); // Lets the settings reach the disk.
      await tester.pump(const Duration(minutes: 5));
      await tester.pumpAndSettle();
      expect(state.player.current, isNull);
      expect(find.byTooltip(t.stop), findsNothing);
    });
  }

  group('the strip of stations in the player', () {
    final strip = find.byType(StationStrip);
    Finder inStrip(Station s) => find.descendant(of: strip, matching: find.text(state.names.title(s)));

    Future<void> logos(WidgetTester tester) async {
      await tester.runAsync(() async {
        for (final e in find.byType(Image).evaluate().toList()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await tester.pumpAndSettle();
    }

    /// As if the station that can't really open here were playing.
    Future<void> pretendPlaying(WidgetTester tester) async {
      await tester.runAsync(() async {});
      state.player.status = PlayStatus.playing;
      state.setFilter(AppTab.tv, state.filters[AppTab.tv]!);
      await tester.pump();
    }

    void expectMiddle(WidgetTester tester, Station s) {
      final at = tester.getCenter(inStrip(s)).dx;
      expect(at, moreOrLessEquals(tester.getCenter(strip).dx, epsilon: 1));
    }

    testWidgets('radio: opens at the current station, and a tap switches', (tester) async {
      await start(tester, 'ar');
      final radios = [for (final s in state.library) if (s.kind == Kind.radio) s].sublist(0, 60);
      await tester.runAsync(() => state.player.play(radios[30], among: radios));
      await tester.pump();
      expect(strip, findsNothing, reason: 'the list itself is on screen');
      await tester.tap(find.text('البث غير متاح الآن'));
      await tester.pumpAndSettle();
      expectMiddle(tester, radios[30]);
      await pretendPlaying(tester);
      await logos(tester);
      await shoot(tester, 'strip_radio');

      await tester.runAsync(() => tester.tap(inStrip(radios[31])));
      await tester.pumpAndSettle();
      expect(state.player.current!.id, radios[31].id);
      expectMiddle(tester, radios[31]);
      await tester.tap(find.byTooltip('المحطة التالية'));
      await tester.pumpAndSettle();
      expect(state.player.current!.id, radios[32].id, reason: 'next goes on along the same list');
      expectMiddle(tester, radios[32]);

      await tester.drag(strip, const Offset(400, 0));
      await tester.pumpAndSettle();
      expect(state.player.current!.id, radios[32].id, reason: 'swiping only looks');
      state.setFilter(AppTab.tv, state.filters[AppTab.tv]!);
      await tester.pumpAndSettle();
      expect(inStrip(radios[32]), findsNothing, reason: 'it stays where it was swiped to');
      await tester.runAsync(() => state.player.stop());
    });

    testWidgets('TV: only channels, on the page and in full screen, where it leaves with the controls', (tester) async {
      await start(tester, 'ar');
      // Without links, as there is no video player here.
      final tv = [
        for (final s in state.library)
          if (s.kind == Kind.tv) Station(id: s.id, name: s.name, latin: s.latin, logo: s.logo, country: s.country, kind: Kind.tv, urls: const []),
      ].sublist(0, 40);
      final radio = state.library.firstWhere((s) => s.kind == Kind.radio);
      await tester.runAsync(() => state.player.play(tv[20], among: [...tv.sublist(0, 21), radio, ...tv.sublist(21)]));
      await tester.pump();
      await tester.tap(find.text('البث غير متاح الآن'));
      await tester.pumpAndSettle();
      expectMiddle(tester, tv[20]);
      expect(inStrip(tv[21]), findsOneWidget);
      expect(inStrip(radio), findsNothing);
      await pretendPlaying(tester);
      await logos(tester);
      await shoot(tester, 'strip_tv');

      await tester.pump(const Duration(seconds: 5));
      await tester.tapAt(const Offset(200, 100));
      await tester.pump();
      await tester.tap(find.byTooltip('ملء الشاشة'));
      await tester.pump();
      tester.view.physicalSize = const Size(800, 360);
      await tester.pump();
      await tester.pump();
      expectMiddle(tester, tv[20]);
      await logos(tester);
      await shoot(tester, 'strip_fullscreen');
      await tester.pump(const Duration(seconds: 3));
      final finger = await tester.startGesture(tester.getCenter(strip));
      await finger.moveBy(const Offset(60, 0));
      await tester.pump(const Duration(seconds: 6));
      expect(strip, findsOneWidget, reason: 'it stays while it is held');
      await finger.up();
      await tester.pump(const Duration(seconds: 3));
      expect(strip, findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      expect(strip, findsNothing);

      await tester.tapAt(const Offset(400, 100));
      await tester.pumpAndSettle();
      final picked = tv[21];
      await tester.runAsync(() => tester.tap(inStrip(picked)));
      await tester.pumpAndSettle();
      expect(state.player.current!.id, picked.id);
      expect(find.byTooltip('الخروج من ملء الشاشة'), findsOneWidget, reason: 'switching stays in full screen');
      await tester.tap(find.byTooltip('الخروج من ملء الشاشة'));
      await tester.pumpAndSettle();
      await shoot(tester, 'strip_sideways');
      await tester.runAsync(() => state.player.stop());
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });

    testWidgets('a station found alone by search still offers the others, and large text fits', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await start(tester, 'en');
      final radio = state.library.lastWhere((s) => s.kind == Kind.radio);
      await tester.runAsync(() => state.player.play(radio, among: [radio]));
      await tester.pump();
      await tester.tap(find.text(Strings.of(tester.element(find.byType(NavigationBar))).statusFailed));
      await tester.pumpAndSettle();
      expect(inStrip(radio), findsOneWidget);
      expect(state.player.canSkip, isFalse);
      await shoot(tester, 'strip_large_text');
      await tester.runAsync(() => state.player.stop());
    });
  });

  testWidgets('favorite lists: make, fill, share a station, rename, delete', (tester) async {
    await start(tester, 'ar');
    Future<void> tap(Finder f) async {
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await tap(find.byIcon(Icons.favorite_border).first);
    expect(state.favoriteLists.single.stations, hasLength(1), reason: 'with one list the heart needs no question');
    final station = state.favoriteLists.single.stations.single;

    await tap(find.text('المفضلة').last);
    await tap(find.text('قائمة جديدة'));
    await tester.enterText(find.byType(TextField), 'المفضلة');
    await tester.pumpAndSettle();
    expect(find.text('لديك قائمة بهذا الاسم.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'أخبار الصباح');
    await tester.pumpAndSettle();
    await tap(find.text('حفظ'));
    expect(find.text('أخبار الصباح (0)'), findsOneWidget);
    await shoot(tester, 'list_empty');

    await tap(find.text('اختيار المحطات'));
    await tap(find.byType(CheckboxListTile).at(0));
    await tap(find.byType(CheckboxListTile).at(1));
    await shoot(tester, 'list_choose');
    await tap(find.text('تم'));
    expect(find.text('أخبار الصباح (2)'), findsOneWidget);

    await tap(find.text('تلفزيون').last);
    await tap(find.byIcon(Icons.favorite).first);
    await shoot(tester, 'list_heart');
    for (final box in [0, 1]) {
      if (!tester.widget<CheckboxListTile>(find.byType(CheckboxListTile).at(box)).value!) {
        await tap(find.byType(CheckboxListTile).at(box));
      }
    }
    await tap(find.text('تم'));
    final shared = state.library.where((s) => state.favoriteLists.every((l) => l.has(s)));
    expect(shared, isNotEmpty, reason: 'one station in both lists');

    await tap(find.text('المفضلة').last);
    await shoot(tester, 'list_full');
    await tap(find.byTooltip('خيارات أخبار الصباح'));
    await shoot(tester, 'list_menu');
    await tap(find.text('إعادة تسمية القائمة'));
    await tester.enterText(find.byType(TextField), 'المساء');
    await tester.pumpAndSettle();
    await tap(find.text('حفظ'));
    expect(state.favoriteLists.map((l) => l.name), ['', 'المساء']);

    await tap(find.byTooltip('خيارات المساء'));
    await tap(find.text('ترتيب القوائم'));
    await shoot(tester, 'list_order');
    final drag = await tester.startGesture(tester.getCenter(find.byIcon(Icons.drag_handle).last));
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 8; i++) {
      await drag.moveBy(const Offset(0, -10));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await drag.up();
    await tester.pumpAndSettle();
    expect(state.favoriteLists.map((l) => l.name), ['المساء', '']);
    await tap(find.text('تم'));

    await tap(find.byTooltip('خيارات المساء'));
    await tap(find.text('حذف القائمة'));
    await tap(find.text('حذف'));
    expect(state.favoriteLists.single.id, 'favorites');
    expect(state.favoriteLists.single.has(station), isTrue);
    expect(find.byTooltip('خيارات المفضلة'), findsOneWidget);
  });

  test('favorites of older versions carry over, and lists are remembered', () async {
    final folder = Directory.systemTemp.createTempSync();
    const old = Station(id: 'x', name: 'X', kind: Kind.radio, urls: ['https://x.fm']);
    await StationStore(folder).saveStations('favorites', [old]);
    Future<AppState> load() => AppState.load(store: StationStore(folder), player: LivePlayer(null));
    final state = await load();
    expect(state.favoriteLists.single.stations.single.name, 'X');
    state.addList('سيارة', first: old);
    state.moveList(1, 0);
    state.saveStation(const Station(id: 'x', name: 'Y', kind: Kind.radio, urls: ['https://x.fm']));
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final next = await load();
    expect(next.favoriteLists.map((l) => (l.name, l.stations.single.name)), [('سيارة', 'Y'), ('', 'Y')]);
    next.deleteStation(next.library.firstWhere((s) => s.id == 'x'));
    expect(next.favoriteLists.map((l) => l.stations.length), [0, 0]);
    next.deleteList(next.favoriteLists.first.id);
    next.deleteList(next.favoriteLists.first.id);
    expect(next.favoriteLists, hasLength(1), reason: 'the last list stays');
  });

  testWidgets('radio tab', (tester) async {
    await start(tester, 'ckb');
    await tester.tap(find.text('ڕادیۆ').last);
    await tester.pumpAndSettle();
    await shoot(tester, 'radio_ckb');
  });
}
