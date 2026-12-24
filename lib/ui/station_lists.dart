import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/online_directory.dart';
import '../data/station_filter.dart';
import '../l10n/app_localizations.dart';
import '../models/station.dart';
import 'labels.dart';
import 'pick_dialog.dart';
import 'player_widgets.dart';

typedef OnStation = void Function(Station);

/// Opens a station picked from a list, so that previous and next can move through the same list.
typedef OnPick = void Function(Station, List<Station> among);

class TvTab extends StatelessWidget {
  const TvTab(this.state, {required this.open, required this.edit, super.key});
  final AppState state;
  final OnPick open;
  final OnStation edit;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _SearchField(state, AppTab.tv, hint: Strings.of(context).searchTv),
      Expanded(
        child: FilteredStations(
          state, AppTab.tv, [for (final s in state.library) if (s.kind == Kind.tv) s], //
          open: open, edit: edit,
        ),
      ),
    ],
  );
}

class FavoritesTab extends StatelessWidget {
  const FavoritesTab(this.state, {required this.open, required this.edit, super.key});
  final AppState state;
  final OnPick open;
  final OnStation edit;

  @override
  Widget build(BuildContext context) => state.favorites.isEmpty
      ? _Notice(Strings.of(context).favoritesEmpty)
      : FilteredStations(state, AppTab.favorites, state.favorites, open: open, edit: edit);
}

class RadioTab extends StatelessWidget {
  const RadioTab(this.state, {required this.open, required this.edit, super.key});
  final AppState state;
  final OnPick open;
  final OnStation edit;

  Future<void> _chooseCountry(BuildContext context) async {
    final picked = await pick(
      context,
      title: Strings.of(context).chooseCountry,
      options: directoryCountries,
      label: state.names.country,
    );
    if (picked != null) unawaited(state.showRadio(CountryRadios(picked.value)));
  }

  @override
  Widget build(BuildContext context) {
    final t = Strings.of(context);
    final source = state.radioSource;
    final query = state.filters[AppTab.radio]!.query.trim();
    void search() {
      if (query.isNotEmpty) unawaited(state.showRadio(RadioSearch(query)));
    }

    Widget list(List<Station> stations, {bool ignoreQuery = false}) =>
        FilteredStations(state, AppTab.radio, stations, open: open, edit: edit, ignoreQuery: ignoreQuery);

    final online = state.online;
    return Column(
      children: [
        _SearchField(state, AppTab.radio, hint: t.searchRadio, onSearch: search),
        _ChipRow([
          _choice(t.sourceMine, source is MyRadios, () => state.showRadio(const MyRadios())),
          _choice(
            source is CountryRadios ? '${t.sourceDirectory}: ${state.names.country(source.code)}' : t.sourceDirectory,
            source is CountryRadios,
            () => _chooseCountry(context),
          ),
          _choice(t.sourceQuran, source is QuranRadios, () => state.showRadio(const QuranRadios())),
          if (query.isNotEmpty) _choice(t.searchOnline(query), source is RadioSearch, search),
        ]),
        Expanded(
          child: source is MyRadios
              ? list([for (final s in state.library) if (s.kind == Kind.radio) s])
              : state.onlineFailed
              ? _Notice(
                  t.loadFailed,
                  action: FilledButton(onPressed: () => state.showRadio(source), child: Text(t.retry)),
                )
              : online == null
              ? const Center(child: CircularProgressIndicator())
              // An online search already matched by name on the server.
              : list(online, ignoreQuery: source is RadioSearch),
        ),
      ],
    );
  }

  Widget _choice(String label, bool selected, VoidCallback onTap) =>
      ChoiceChip(label: Text(label), selected: selected, onSelected: (_) => onTap());
}

/// The filter chips and the list they act on.
class FilteredStations extends StatelessWidget {
  const FilteredStations(
    this.state,
    this.tab,
    this.stations, {
    required this.open,
    required this.edit,
    this.ignoreQuery = false,
    super.key,
  });

  final AppState state;
  final AppTab tab;
  final List<Station> stations;
  final OnPick open;
  final OnStation edit;
  final bool ignoreQuery;

  Future<void> _choose(BuildContext context, Field field) async {
    final t = Strings.of(context);
    String label(Field f, String v) => state.label(t, f, v);
    final filter = state.filters[tab]!;
    final picked = await pick(
      context,
      title: t.field(field),
      options: filter.options(field, stations, label),
      label: (v) => label(field, v),
    );
    if (picked != null) state.setFilter(tab, state.filters[tab]!.choose(field, picked.value));
  }

  Future<void> _arrange(BuildContext context) async {
    final t = Strings.of(context);
    final picked = await pick<Field?>(
      context,
      title: t.arrangeTitle,
      options: [...Field.values, null],
      label: (f) => f == null ? t.fieldName : t.field(f),
      selected: state.filters[tab]!.arrangeBy,
    );
    if (picked != null) state.setFilter(tab, state.filters[tab]!.arranged(picked.value));
  }

  @override
  Widget build(BuildContext context) {
    final t = Strings.of(context);
    final filter = state.filters[tab]!;
    String label(Field f, String v) => state.label(t, f, v);
    final shown = (ignoreQuery ? filter.withQuery('') : filter).apply(stations);
    // One flat list of headings (String) and stations keeps scrolling fast with thousands of rows.
    final rows = <Object>[
      for (final MapEntry(:key, :value) in filter.arrange(shown, label).entries) ...[
        if (key != null) '${label(filter.arrangeBy!, key)} (${value.length})',
        ...value,
      ],
    ];
    final inOrder = rows.whereType<Station>().toList();
    final by = filter.arrangeBy;
    return Column(
      children: [
        _ChipRow([
          for (final field in Field.values)
            if (filter.chosen[field] case final value?)
              InputChip(
                label: Text(label(field, value)),
                selected: true,
                showCheckmark: false,
                deleteButtonTooltipMessage: t.clearFilter(t.field(field)),
                onDeleted: () => state.setFilter(tab, filter.choose(field, null)),
                onPressed: () => _choose(context, field),
              )
            else
              ActionChip(
                label: Row(mainAxisSize: MainAxisSize.min, children: [Text(t.field(field)), const Icon(Icons.arrow_drop_down, size: 18)]),
                onPressed: () => _choose(context, field),
              ),
          ActionChip(
            avatar: const Icon(Icons.sort, size: 18),
            label: Text(t.arrangedBy(by == null ? t.fieldName : t.field(by))),
            onPressed: () => _arrange(context),
          ),
        ]),
        Expanded(
          child: rows.isEmpty
              ? _Notice(t.noResults)
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: rows.length,
                  itemBuilder: (context, i) => switch (rows[i]) {
                    final Station s => StationTile(state, s, open: (s) => open(s, inOrder), edit: edit),
                    final heading => Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 20, 4),
                      child: Text(
                        '$heading',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.secondary),
                      ),
                    ),
                  },
                ),
        ),
      ],
    );
  }
}

class StationTile extends StatelessWidget {
  const StationTile(this.state, this.station, {required this.open, required this.edit, super.key});
  final AppState state;
  final Station station;
  final OnStation open, edit;

  @override
  Widget build(BuildContext context) {
    final t = Strings.of(context);
    final mine = state.isInLibrary(station);
    final title = state.names.title(station);
    return ListTile(
      contentPadding: const EdgeInsetsDirectional.only(start: 16, end: 4),
      selected: state.player.current?.id == station.id,
      selectedTileColor: Theme.of(context).colorScheme.secondaryContainer,
      leading: StationBadge(station, size: 44),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(state.summary(t, station), maxLines: 1, overflow: TextOverflow.ellipsis),
      onTap: () => open(station),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FavoriteButton(state, station),
          PopupMenuButton<VoidCallback>(
            tooltip: t.optionsFor(title),
            onSelected: (action) => action(),
            itemBuilder: (_) => [
              if (!mine) menuItem(Icons.add, t.saveToMine, () => state.saveStation(station)),
              menuItem(Icons.edit, t.edit, () => edit(station)),
              if (mine) menuItem(Icons.delete, t.delete, () => state.deleteStation(station)),
            ],
          ),
        ],
      ),
    );
  }
}

PopupMenuItem<VoidCallback> menuItem(IconData icon, String label, VoidCallback action) => PopupMenuItem(
  value: action,
  child: Row(children: [Icon(icon), const SizedBox(width: 12), Flexible(child: Text(label))]),
);

class _ChipRow extends StatelessWidget {
  const _ChipRow(this.chips);
  final List<Widget> chips;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(spacing: 8, children: chips),
    ),
  );
}

class _SearchField extends StatefulWidget {
  const _SearchField(this.state, this.tab, {required this.hint, this.onSearch});
  final AppState state;
  final AppTab tab;
  final String hint;
  final VoidCallback? onSearch;

  @override
  State<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<_SearchField> {
  late final _text = TextEditingController(text: _filter.query);

  StationFilter get _filter => widget.state.filters[widget.tab]!;
  void _changed(String q) => widget.state.setFilter(widget.tab, _filter.withQuery(q));

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
    child: TextField(
      controller: _text,
      onChanged: _changed,
      onSubmitted: (_) => widget.onSearch?.call(),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: widget.hint,
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _filter.query.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close),
                tooltip: Strings.of(context).clearSearch,
                onPressed: () {
                  _text.clear();
                  _changed('');
                },
              ),
        filled: true,
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      ),
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice(this.text, {this.action});
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [Text(text, textAlign: TextAlign.center), ?action],
      ),
    ),
  );
}
