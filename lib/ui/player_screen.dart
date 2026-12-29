import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../app_state.dart';
import '../l10n/app_localizations.dart';
import '../models/station.dart';
import '../player/live_player.dart';
import 'cast_dialog.dart';
import 'labels.dart';
import 'player_widgets.dart';
import 'sleep_timer.dart';
import 'station_strip.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen(this.state, this.station, {required this.onClose, super.key});
  final AppState state;
  final Station station;
  final VoidCallback onClose;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  bool _fullscreen = false;
  bool _controls = true;
  Timer? _hide;

  LivePlayer get player => widget.state.player;

  @override
  void initState() {
    super.initState();
    _showControls(true);
  }

  /// Controls leave the picture by themselves, but stay while it is paused or loading.
  void _showControls(bool on) {
    _hide?.cancel();
    if (on) _hide = Timer(const Duration(seconds: 4), () => setState(() => _controls = false));
    _controls = on;
  }

  void _setFullscreen(bool on) {
    setState(() {
      _fullscreen = on;
      _showControls(true);
    });
    SystemChrome.setEnabledSystemUIMode(on ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations(
      on ? const [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight] : const [],
    );
  }

  @override
  void dispose() {
    _hide?.cancel();
    if (_fullscreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      SystemChrome.setPreferredOrientations(const []);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Strings.of(context);
    final station = widget.station;
    final tv = station.kind == Kind.tv;
    if (tv && player.inPip && player.tv == null) return Material(color: Colors.black, child: _picture(t, controls: false));

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _fullscreen ? _setFullscreen(false) : widget.onClose();
      },
      child: tv && _fullscreen
          ? Scaffold(backgroundColor: Colors.black, body: _picture(t, controls: true))
          : _page(context, t, station, tv),
    );
  }

  Widget _page(BuildContext context, Strings t, Station station, bool tv) {
    final text = Theme.of(context).textTheme;
    final info = [
      Text(widget.state.names.title(station), style: text.headlineSmall, textAlign: TextAlign.center),
      const SizedBox(height: 4),
      Text(widget.state.summary(t, station), textAlign: TextAlign.center),
      const SizedBox(height: 8),
      StatusText(player),
      if (player.sleepLeft != null) ...[const SizedBox(height: 8), SleepCountdown(player)],
    ];
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.keyboard_arrow_down), tooltip: t.back, onPressed: widget.onClose),
        actions: [SleepButton(widget.state), CastButton(player), FavoriteButton(widget.state, station)],
      ),
      bottomNavigationBar: StationStrip(widget.state, station),
      body: SafeArea(
        child: tv
            ? LayoutBuilder(
                builder: (context, box) => ListView(
                  children: [
                    Center(
                      child: ConstrainedBox(
                        // On a phone held sideways, all of the picture stays above the strip.
                        constraints: BoxConstraints(maxHeight: min(box.maxHeight, MediaQuery.sizeOf(context).height * 0.7)),
                        child: AspectRatio(aspectRatio: 16 / 9, child: _picture(t, controls: true)),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: Column(children: info)),
                  ],
                ),
              )
            : Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      StationBadge(station, size: 180),
                      const SizedBox(height: 32),
                      ...info,
                      if (player.nowPlaying case final text? when player.status != PlayStatus.failed) ...[const SizedBox(height: 16), NowPlaying(text)],
                      const SizedBox(height: 24),
                      TransportButtons(player, size: 56, gap: 16),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _picture(Strings t, {required bool controls}) {
    final video = player.video;
    final failed = player.status == PlayStatus.failed;
    final onTv = player.tv?.device.name;
    final showControls = controls && !failed && (_controls || onTv != null || player.status != PlayStatus.playing);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _showControls(!_controls)),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Colors.black),
          if (video != null && !failed)
            Center(
              child: AspectRatio(
                aspectRatio: video.value.aspectRatio,
                child: VideoPlayer(video),
              ),
            ),
          if (onTv != null && !failed)
            Align(
              alignment: const Alignment(0, -0.75),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  const Icon(Icons.cast_connected, color: Colors.white),
                  Flexible(child: Text(t.castingOn(onTv), style: const TextStyle(color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis)),
                ],
              ),
            ),
          if (failed)
            Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    Text(player.tv == null ? t.failedHint : t.castFailedHint, style: const TextStyle(color: Colors.white), textAlign: TextAlign.center),
                    if (controls) IconTheme(data: const IconThemeData(color: Colors.white), child: TransportButtons(player, size: 40, gap: 16)),
                    if (controls && player.tv?.report != null) CastReportButton(player, color: Colors.white),
                  ],
                ),
              ),
            )
          else if (showControls) ...[
            Center(
              child: DecoratedBox(
                decoration: const BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.all(Radius.circular(40))),
                child: IconTheme(
                  data: const IconThemeData(color: Colors.white),
                  child: TransportButtons(player, size: 40, gap: 16),
                ),
              ),
            ),
          ] else if (player.status == PlayStatus.loading)
            const Center(child: CircularProgressIndicator()),
          if (controls && onTv == null && (showControls || failed))
            Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                IconButton(
                  icon: Icon(_fullscreen ? Icons.fullscreen_exit : Icons.fullscreen, color: Colors.white),
                  style: IconButton.styleFrom(backgroundColor: Colors.black54),
                  tooltip: _fullscreen ? t.exitFullscreen : t.fullscreen,
                  onPressed: () => _setFullscreen(!_fullscreen),
                ),
                if (_fullscreen)
                  // The controls must not leave while the strip is being swiped.
                  Listener(
                    onPointerDown: (_) => _hide?.cancel(),
                    onPointerUp: (_) => _showControls(true),
                    onPointerCancel: (_) => _showControls(true),
                    child: StationStrip(widget.state, widget.station, overPicture: true),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
