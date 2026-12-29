import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models/station.dart';
import 'labels.dart';
import 'player_widgets.dart';

/// The stations around the one being played, in a row to swipe through and tap.
class StationStrip extends StatefulWidget {
  const StationStrip(this.state, this.station, {this.overPicture = false, super.key});
  final AppState state;
  final Station station;

  /// Drawn on top of the TV picture instead of on the page.
  final bool overPicture;

  @override
  State<StationStrip> createState() => _StationStripState();
}

class _StationStripState extends State<StationStrip> {
  static const _itemWidth = 88.0, _logo = 52.0, _padding = 8.0;

  ScrollController? _scroll;
  double _width = 0;

  /// The list the station was picked from; a station opened on its own gets the whole library.
  List<Station> get _stations {
    final player = widget.state.player;
    if (player.canSkip) return player.neighbours;
    return [for (final s in widget.state.library) if (s.kind == widget.station.kind) s];
  }

  /// Where the row must stand to have the current station in the middle.
  double _middle(List<Station> stations) {
    final at = stations.indexWhere((s) => s.id == widget.station.id);
    final longest = max(0.0, stations.length * _itemWidth + 2 * _padding - _width);
    return (_padding + (at + 0.5) * _itemWidth - _width / 2).clamp(0.0, longest);
  }

  void _toMiddle({required bool animate}) => WidgetsBinding.instance.addPostFrameCallback((_) {
    final scroll = _scroll;
    if (!mounted || scroll == null || !scroll.hasClients) return;
    final to = _middle(_stations);
    if (animate) {
      unawaited(scroll.animateTo(to, duration: const Duration(milliseconds: 300), curve: Curves.easeOut));
    } else {
      scroll.jumpTo(to);
    }
  });

  @override
  void didUpdateWidget(StationStrip old) {
    super.didUpdateWidget(old);
    if (old.station.id != widget.station.id) _toMiddle(animate: true);
  }

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stations = _stations;
    if (stations.length < 2) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.labelSmall!.copyWith(height: 1.3);
    // Two lines of a name; very large text would leave no room for the picture.
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4);
    final names = (scaler.scale(style.fontSize!) * 1.3 * 2).ceilToDouble() + 2;
    return Material(
      color: widget.overPicture ? Colors.black54 : colors.surfaceContainer,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: _logo + 4 + names + 2 * 6 + 2 * _padding,
          child: LayoutBuilder(
            builder: (context, box) {
              if (_width != box.maxWidth) {
                _width = box.maxWidth;
                // The first time it opens in place; later the phone was turned.
                if (_scroll == null) {
                  _scroll = ScrollController(initialScrollOffset: _middle(stations));
                } else {
                  _toMiddle(animate: false);
                }
              }
              return ListView.builder(
                controller: _scroll,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.all(_padding),
                itemExtent: _itemWidth,
                itemCount: stations.length,
                itemBuilder: (context, i) => _item(stations, stations[i], colors, style, scaler),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _item(List<Station> stations, Station station, ColorScheme colors, TextStyle style, TextScaler scaler) {
    final current = station.id == widget.station.id;
    final (back, ink) = switch ((widget.overPicture, current)) {
      (true, true) => (Colors.white30, Colors.white),
      (true, false) => (Colors.transparent, Colors.white),
      (false, true) => (colors.secondaryContainer, colors.onSecondaryContainer),
      (false, false) => (Colors.transparent, colors.onSurfaceVariant),
    };
    return Semantics(
      button: true,
      selected: current,
      child: Material(
        color: back,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => unawaited(widget.state.player.play(station, among: stations)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Column(
              spacing: 4,
              children: [
                StationBadge(station, size: _logo),
                Expanded(
                  child: Text(
                    widget.state.names.title(station),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    textScaler: scaler,
                    style: style.copyWith(color: ink, fontWeight: current ? FontWeight.bold : null),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
