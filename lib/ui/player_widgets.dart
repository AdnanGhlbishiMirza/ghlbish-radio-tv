import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../l10n/app_localizations.dart';
import '../models/station.dart';
import '../player/live_player.dart';
import 'favorites.dart';
import 'labels.dart';
import 'sleep_timer.dart';

class StationBadge extends StatelessWidget {
  const StationBadge(this.station, {required this.size, super.key});
  final Station station;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final icon = ColoredBox(
      color: colors.primaryContainer,
      child: Icon(station.kind == Kind.tv ? Icons.live_tv : Icons.radio, size: size / 2, color: colors.onPrimaryContainer),
    );
    final logo = station.logo;
    final pixels = (size * MediaQuery.devicePixelRatioOf(context)).round();
    return ClipRRect(
      borderRadius: BorderRadius.circular(size / 4),
      child: SizedBox.square(
        dimension: size,
        child: logo.isEmpty
            ? icon
            : logo.startsWith('assets/')
            ? Image.asset(logo, excludeFromSemantics: true, errorBuilder: (_, _, _) => icon)
            : Image.network(
                logo,
                cacheWidth: pixels,
                excludeFromSemantics: true,
                // Web logos are often see-through and drawn for white paper.
                frameBuilder: (_, picture, frame, _) => frame == null
                    ? icon
                    : ColoredBox(
                        color: Colors.white,
                        child: Padding(padding: EdgeInsets.all(size / 12), child: picture),
                      ),
                errorBuilder: (_, _, _) => icon,
              ),
      ),
    );
  }
}

/// With one list the heart puts the station in it or takes it out; with more it asks which.
class FavoriteButton extends StatelessWidget {
  const FavoriteButton(this.state, this.station, {super.key});
  final AppState state;
  final Station station;

  @override
  Widget build(BuildContext context) {
    final t = Strings.of(context);
    final on = state.isFavorite(station);
    final only = state.favoriteLists.length == 1 ? state.favoriteLists.first : null;
    final name = state.names.title(station);
    return IconButton(
      icon: Icon(on ? Icons.favorite : Icons.favorite_border, color: on ? Theme.of(context).colorScheme.secondary : null),
      tooltip: only == null
          ? t.listsFor(name)
          : on
          ? t.favoriteRemove(name)
          : t.favoriteAdd(name),
      onPressed: () => only == null
          ? unawaited(chooseLists(context, state, station))
          : state.setInList(only.id, station, !on),
    );
  }
}

class PlayPauseButton extends StatelessWidget {
  const PlayPauseButton(this.player, {this.size = 24, super.key});
  final LivePlayer player;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = Strings.of(context);
    if (player.status == PlayStatus.loading) {
      return SizedBox.square(
        dimension: size + 24,
        child: const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 3)),
      );
    }
    final (icon, label) = switch (player.status) {
      PlayStatus.playing => (Icons.pause, t.pause),
      PlayStatus.failed => (Icons.refresh, t.retry),
      _ => (Icons.play_arrow, t.play),
    };
    return IconButton(icon: Icon(icon), iconSize: size, tooltip: label, onPressed: player.toggle);
  }
}

/// Previous, play and next, in that order in every language, as on other media controls.
class TransportButtons extends StatelessWidget {
  const TransportButtons(this.player, {required this.size, this.gap = 0, this.density, super.key});
  final LivePlayer player;
  final double size, gap;
  final VisualDensity? density;

  @override
  Widget build(BuildContext context) {
    final t = Strings.of(context);
    Widget skip(IconData icon, String label, int step) => IconButton(
      icon: Icon(icon), iconSize: size, visualDensity: density, tooltip: label, //
      onPressed: () => player.skip(step),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      textDirection: TextDirection.ltr,
      spacing: gap,
      children: [
        if (player.canSkip) skip(Icons.skip_previous, t.previousStation, -1),
        PlayPauseButton(player, size: size),
        if (player.canSkip) skip(Icons.skip_next, t.nextStation, 1),
      ],
    );
  }
}

class StatusText extends StatelessWidget {
  const StatusText(this.player, {super.key});
  final LivePlayer player;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final t = Strings.of(context);
    final tv = player.tv;
    return Text(
      tv != null && player.status == PlayStatus.playing ? t.castingOn(tv.device.name) : t.status(player.status),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: player.status == PlayStatus.failed ? colors.error : colors.primary,
      ),
    );
  }
}

/// The song or programme named by the radio stream.
class NowPlaying extends StatelessWidget {
  const NowPlaying(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(color: colors.secondaryContainer, borderRadius: BorderRadius.circular(16)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          Icon(Icons.music_note, color: colors.onSecondaryContainer),
          Flexible(
            child: Text(
              text,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(color: colors.onSecondaryContainer),
            ),
          ),
        ],
      ),
    );
  }
}

class MiniPlayer extends StatelessWidget {
  const MiniPlayer(this.state, this.station, {required this.onOpen, super.key});
  final AppState state;
  final Station station;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surfaceContainerHighest,
    child: ListTile(
      contentPadding: const EdgeInsetsDirectional.only(start: 16, end: 4),
      leading: StationBadge(station, size: 40),
      title: Text(state.names.title(station), maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Row(
        spacing: 8,
        children: [
          Flexible(
            child: switch (state.player.nowPlaying) {
              final text? when state.player.status == PlayStatus.playing => Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
              _ => StatusText(state.player),
            },
          ),
          if (state.player.sleepLeft != null) SleepCountdown(state.player),
        ],
      ),
      onTap: onOpen,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TransportButtons(state.player, size: 24, density: VisualDensity.compact),
          IconButton(icon: const Icon(Icons.close), tooltip: Strings.of(context).stop, onPressed: state.player.stop),
        ],
      ),
    ),
  );
}
