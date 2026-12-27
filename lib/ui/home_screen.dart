import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../l10n/app_localizations.dart';
import '../models/station.dart';
import 'add_menu.dart';
import 'cast_dialog.dart';
import 'edit_dialog.dart';
import 'favorites.dart';
import 'labels.dart';
import 'pick_dialog.dart';
import 'player_screen.dart';
import 'player_widgets.dart';
import 'station_lists.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen(this.state, {super.key});
  final AppState state;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  AppTab _tab = AppTab.tv;
  bool _playerOpen = false;
  late final StreamSubscription<Message> _messages;

  AppState get state => widget.state;

  @override
  void initState() {
    super.initState();
    _messages = state.messages.stream.listen((message) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message(Strings.of(context))), duration: const Duration(seconds: 6)),
      );
    });
  }

  @override
  void dispose() {
    _messages.cancel();
    super.dispose();
  }

  void _open(Station station, List<Station> among) {
    unawaited(state.player.play(station, among: among));
    if (station.kind == Kind.tv) setState(() => _playerOpen = true);
  }

  Future<void> _edit(Station station) async {
    final edited = await showDialog<Station>(context: context, builder: (_) => EditDialog(state, station));
    if (edited != null) state.saveStation(edited);
  }

  Future<void> _chooseLanguage() async {
    final t = Strings.of(context);
    final picked = await pick<String?>(
      context,
      title: t.appLanguage,
      options: [null, ...uiLanguages.keys],
      label: (code) => code == null ? t.systemLanguage : uiLanguages[code]!,
      selected: state.locale?.languageCode,
    );
    if (picked != null) state.setLocale(picked.value == null ? null : Locale(picked.value!));
  }

  Future<void> _chooseTheme() async {
    final t = Strings.of(context);
    final picked = await pick<ThemeMode>(
      context,
      title: t.appTheme,
      options: ThemeMode.values,
      label: t.theme,
      selected: state.themeMode,
    );
    if (picked != null) state.setThemeMode(picked.value);
  }

  @override
  Widget build(BuildContext context) {
    final t = Strings.of(context);
    final player = state.player;
    final current = player.current;
    if (current == null) {
      // Stopped from outside, by the sleep timer or the notification: the next station starts small again.
      _playerOpen = false;
      // The list doesn't fit the floating window.
      if (player.inPip) return const Material(color: Colors.black, child: Icon(Icons.bedtime, color: Colors.white));
    }
    if (current != null && (_playerOpen || (player.inPip && current.kind == Kind.tv))) {
      return PlayerScreen(state, current, onClose: () => setState(() => _playerOpen = false));
    }

    final titles = {AppTab.tv: t.tabTv, AppTab.radio: t.tabRadio, AppTab.favorites: t.tabFavorites};
    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_tab]!, style: const TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          CastButton(player),
          IconButton(icon: const Icon(Icons.brightness_6), tooltip: t.appTheme, onPressed: _chooseTheme),
          IconButton(icon: const Icon(Icons.language), tooltip: t.appLanguage, onPressed: _chooseLanguage),
          AddMenu(
            state,
            onNew: () => _edit(Station(id: '', name: '', kind: _tab == AppTab.radio ? Kind.radio : Kind.tv, urls: const [])),
          ),
        ],
        bottom: state.importing
            ? const PreferredSize(preferredSize: Size.fromHeight(4), child: LinearProgressIndicator())
            : null,
      ),
      body: switch (_tab) {
        AppTab.tv => TvTab(state, open: _open, edit: _edit),
        AppTab.radio => RadioTab(state, open: _open, edit: _edit),
        AppTab.favorites => FavoritesTab(state, open: _open, edit: _edit),
      },
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (current != null) MiniPlayer(state, current, onOpen: () => setState(() => _playerOpen = true)),
          NavigationBar(
            selectedIndex: _tab.index,
            onDestinationSelected: (i) => setState(() => _tab = AppTab.values[i]),
            destinations: [
              NavigationDestination(icon: const Icon(Icons.live_tv), label: t.tabTv),
              NavigationDestination(icon: const Icon(Icons.radio), label: t.tabRadio),
              NavigationDestination(icon: const Icon(Icons.favorite), label: t.tabFavorites),
            ],
          ),
        ],
      ),
    );
  }
}
