import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/names.dart';
import '../data/station_filter.dart';
import '../l10n/app_localizations.dart';
import '../models/favorite_list.dart';
import '../models/station.dart';
import 'labels.dart';
import 'player_widgets.dart';
import 'station_lists.dart';

class FavoritesTab extends StatelessWidget {
  const FavoritesTab(this.state, {required this.open, required this.edit, super.key});
  final AppState state;
  final OnPick open;
  final OnStation edit;

  @override
  Widget build(BuildContext context) {
    final t = Strings.of(context);
    final lists = state.favoriteLists;
    final list = state.openList;
    void chooseStations() => unawaited(
      showDialog<void>(context: context, builder: (_) => _StationsDialog(state, list.id)),
    );
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: ChipRow([
                for (final l in lists)
                  ChoiceChip(
                    label: Text('${t.listTitle(l)} (${l.stations.length})'),
                    selected: l.id == list.id,
                    onSelected: (_) => state.showList(l.id),
                  ),
                ActionChip(
                  avatar: const Icon(Icons.add, size: 18),
                  label: Text(t.newList),
                  onPressed: () => unawaited(createList(context, state)),
                ),
              ]),
            ),
            PopupMenuButton<VoidCallback>(
              tooltip: t.optionsFor(t.listTitle(list)),
              onSelected: (action) => action(),
              itemBuilder: (_) => [
                menuItem(Icons.playlist_add_check, t.chooseStations, chooseStations),
                menuItem(Icons.edit, t.renameList, () => unawaited(_rename(context, list))),
                if (lists.length > 1) ...[
                  menuItem(Icons.swap_vert, t.reorderLists, () => unawaited(_reorder(context))),
                  menuItem(Icons.delete, t.deleteList, () => unawaited(_delete(context, list))),
                ],
              ],
            ),
          ],
        ),
        Expanded(
          child: list.stations.isEmpty
              ? Notice(
                  lists.length == 1 ? t.favoritesEmpty : t.listEmpty,
                  action: FilledButton.tonal(onPressed: chooseStations, child: Text(t.chooseStations)),
                )
              : FilteredStations(
                  state, AppTab.favorites, list.stations, //
                  open: open, edit: edit, key: ValueKey(list.id),
                ),
        ),
      ],
    );
  }

  Future<void> _rename(BuildContext context, FavoriteList list) async {
    final name = await _askName(context, state, title: Strings.of(context).renameList, list: list);
    if (name != null) state.renameList(list.id, name);
  }

  Future<void> _delete(BuildContext context, FavoriteList list) async {
    final t = Strings.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.deleteListQuestion(t.listTitle(list))),
        content: Text(t.deleteListNote),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(t.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(t.delete)),
        ],
      ),
    );
    if (sure ?? false) state.deleteList(list.id);
  }

  Future<void> _reorder(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) {
      final t = Strings.of(context);
      return AlertDialog(
        title: Text(t.reorderLists),
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        content: SizedBox(
          width: 320,
          child: ListenableBuilder(
            listenable: state,
            builder: (context, _) => ReorderableListView(
              shrinkWrap: true,
              buildDefaultDragHandles: false,
              onReorderItem: state.moveList,
              children: [
                for (final (i, l) in state.favoriteLists.indexed)
                  // The whole row can be dragged at once, without a long press.
                  ReorderableDragStartListener(
                    key: ValueKey(l.id),
                    index: i,
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                      title: Text(t.listTitle(l), maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: const Icon(Icons.drag_handle),
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(t.done))],
      );
    },
  );
}

/// Asks for a name and makes the list, with [first] in it when given.
Future<void> createList(BuildContext context, AppState state, {Station? first}) async {
  final name = await _askName(context, state, title: Strings.of(context).newList);
  if (name != null) state.addList(name, first: first);
}

/// Lets the user tick the lists [station] belongs to.
Future<void> chooseLists(BuildContext context, AppState state, Station station) => showDialog<void>(
  context: context,
  builder: (context) {
    final t = Strings.of(context);
    return AlertDialog(
      title: Text(t.listsFor(state.names.title(station))),
      contentPadding: const EdgeInsets.symmetric(vertical: 12),
      content: SizedBox(
        width: 320,
        child: ListenableBuilder(
          listenable: state,
          builder: (context, _) => ListView(
            shrinkWrap: true,
            children: [
              for (final l in state.favoriteLists)
                CheckboxListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                  title: Text(t.listTitle(l), maxLines: 1, overflow: TextOverflow.ellipsis),
                  value: l.has(station),
                  onChanged: (on) => state.setInList(l.id, station, on!),
                ),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                title: Text(t.newList),
                trailing: const Icon(Icons.add),
                onTap: () => unawaited(createList(context, state, first: station)),
              ),
            ],
          ),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(t.done))],
    );
  },
);

Future<String?> _askName(BuildContext context, AppState state, {required String title, FavoriteList? list}) =>
    showDialog<String>(context: context, builder: (_) => _NameDialog(state, title: title, list: list));

class _NameDialog extends StatefulWidget {
  const _NameDialog(this.state, {required this.title, this.list});
  final AppState state;
  final String title;

  /// The list being renamed; null for a new one.
  final FavoriteList? list;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _name = TextEditingController(text: widget.list?.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Strings.of(context);
    final name = _name.text.trim();
    final taken = widget.state.favoriteLists.any(
      (l) => l.id != widget.list?.id && normalize(t.listTitle(l)) == normalize(name),
    );
    final valid = name.isNotEmpty && !taken;
    return AlertDialog(
      title: Text(widget.title),
      scrollable: true,
      content: TextField(
        controller: _name,
        autofocus: true,
        maxLength: 40,
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) {
          if (valid) Navigator.pop(context, name);
        },
        decoration: InputDecoration(labelText: t.listName, errorText: taken ? t.listNameTaken : null),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(t.cancel)),
        FilledButton(onPressed: valid ? () => Navigator.pop(context, name) : null, child: Text(t.save)),
      ],
    );
  }
}

/// Every station with a tick, to fill a list in one go.
class _StationsDialog extends StatefulWidget {
  const _StationsDialog(this.state, this.listId);
  final AppState state;
  final String listId;

  @override
  State<_StationsDialog> createState() => _StationsDialogState();
}

class _StationsDialogState extends State<_StationsDialog> {
  String _query = '';
  Kind? _kind;

  AppState get state => widget.state;
  FavoriteList get _list => state.favoriteLists.firstWhere((l) => l.id == widget.listId);

  /// Stations already in the list come first. Fixed on opening, so rows don't jump when ticked.
  late final List<Station> _all = () {
    final chosen = {for (final s in _list.stations) s.id};
    final rest = [for (final s in state.library) if (!chosen.contains(s.id)) s];
    return [..._list.stations, ...const StationFilter(arrangeBy: null).arrange(rest, (_, v) => v)[null]!];
  }();

  @override
  Widget build(BuildContext context) {
    final t = Strings.of(context);
    final shown = [
      for (final s in StationFilter(query: _query).apply(_all))
        if (_kind == null || s.kind == _kind) s,
    ];
    return Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text(t.listTitle(_list), maxLines: 1, overflow: TextOverflow.ellipsis),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(t.done)), const SizedBox(width: 8)],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                onChanged: (q) => setState(() => _query = q),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: t.searchStations,
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                ),
              ),
            ),
            ChipRow([
              for (final kind in Kind.values)
                FilterChip(
                  label: Text(kind == Kind.tv ? t.tabTv : t.tabRadio),
                  selected: _kind == kind,
                  onSelected: (on) => setState(() => _kind = on ? kind : null),
                ),
            ]),
            Expanded(
              child: shown.isEmpty
                  ? Notice(t.noResults)
                  : ListenableBuilder(
                      listenable: state,
                      builder: (context, _) {
                        final list = _list;
                        return ListView.builder(
                          itemCount: shown.length,
                          itemBuilder: (context, i) {
                            final s = shown[i];
                            return CheckboxListTile(
                              secondary: StationBadge(s, size: 40),
                              title: Text(state.names.title(s), maxLines: 1, overflow: TextOverflow.ellipsis),
                              subtitle: Text(state.summary(t, s), maxLines: 1, overflow: TextOverflow.ellipsis),
                              value: list.has(s),
                              onChanged: (on) => state.setInList(widget.listId, s, on!),
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
