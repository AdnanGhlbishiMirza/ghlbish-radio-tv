import 'package:audio_service/audio_service.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:path_provider/path_provider.dart';

import 'app_state.dart';
import 'data/station_store.dart';
import 'l10n/app_localizations.dart';
import 'l10n/kurdish_fallback.dart';
import 'player/car_menu.dart';
import 'player/live_player.dart';
import 'player/radio_handler.dart';
import 'ui/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final radio = await AudioService.init(
    builder: RadioHandler.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'app.bathmubashir.radio',
      androidNotificationChannelName: 'Radio',
      androidNotificationIcon: 'drawable/ic_stat_live',
      androidNotificationOngoing: true,
      androidBrowsableRootExtras: carExtras,
    ),
  );
  await radio.configureSession();
  final state = await AppState.load(
    store: StationStore(await getApplicationSupportDirectory()),
    player: LivePlayer(radio),
  );
  radio.menu.complete(CarMenu(state, onFavorites: () => radio.favoritesChanged.add(const {})));
  runApp(LiveApp(state));
}

class LiveApp extends StatelessWidget {
  const LiveApp(this.state, {super.key});
  final AppState state;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) => MaterialApp(
      onGenerateTitle: (context) => Strings.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      themeMode: state.themeMode,
      locale: state.locale,
      supportedLocales: Strings.supportedLocales,
      localizationsDelegates: const [
        Strings.delegate,
        ...kurdishFallbackDelegates,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      builder: (context, child) {
        state.names.ui = Localizations.localeOf(context).languageCode;
        return child!;
      },
      home: HomeScreen(state),
    ),
  );
}

ThemeData _theme(Brightness brightness) => ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: const Color(0xFF0B6B5B),
    brightness: brightness,
    // The logo's gold is too pale to read on white.
    secondary: brightness == Brightness.dark ? const Color(0xFFF2C14E) : const Color(0xFF7A5900),
  ),
);
