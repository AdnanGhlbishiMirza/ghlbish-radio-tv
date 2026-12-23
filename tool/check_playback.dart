// Plays every bundled station in the real app for a few seconds and writes what happened to Documents/result.tsv.
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/widgets.dart';
import 'package:live_player/app_state.dart';
import 'package:live_player/data/station_store.dart';
import 'package:live_player/main.dart' show LiveApp;
import 'package:live_player/models/station.dart';
import 'package:live_player/player/live_player.dart';
import 'package:live_player/player/radio_handler.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final out = File('${(await getApplicationDocumentsDirectory()).path}/result.tsv');
  await out.writeAsString('');
  void write(List<Object?> row) => out.writeAsStringSync(
    '${row.map((c) => '$c'.replaceAll(RegExp(r'\s+'), ' ')).join('\t')}\n',
    mode: FileMode.append,
    flush: true,
  );
  final errors = <String>[];
  debugPrint = (message, {wrapWidth}) {
    if (message != null && message.startsWith('Could not play')) errors.add(message);
  };
  FlutterError.onError = (d) => write(['FLUTTER_ERROR', d.exceptionAsString()]);

  final radio = await AudioService.init(builder: RadioHandler.new, config: const AudioServiceConfig());
  await radio.configureSession();
  final player = LivePlayer(radio);
  final state = await AppState.load(store: StationStore(await getApplicationSupportDirectory()), player: player);
  state.locale = const Locale('ar');
  player.inPip = true; // Shows the TV picture without a tap.
  runApp(LiveApp(state));
  await Future<void>.delayed(const Duration(seconds: 3));

  // The players' own positions stand still on live streams, whose length iOS does not know.
  Future<Duration> position() async {
    if (player.current?.kind == Kind.tv) {
      final video = player.video;
      return video == null ? Duration.zero : await VideoPlayerPlatform.instance.getPosition(video.playerId);
    }
    final event = radio.player.playbackEvent;
    return event.bufferedPosition > event.updatePosition ? event.bufferedPosition : event.updatePosition;
  }

  final all = [...state.library];
  // TV and radio take turns, so an early stop still says something about both.
  final tv = all.where((s) => s.kind == Kind.tv).toList();
  final fm = all.where((s) => s.kind == Kind.radio).toList();
  final order = [
    for (var i = 0; i < tv.length || i < fm.length; i++) ...[if (i < tv.length) tv[i], if (i < fm.length) fm[i]],
  ];
  for (final s in order) {
    errors.clear();
    final clock = Stopwatch()..start();
    player.play(s).ignore();
    while (player.status != PlayStatus.playing && player.status != PlayStatus.failed && clock.elapsed.inSeconds < 25) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    final opened = clock.elapsedMilliseconds;
    final status = player.status;
    var advanced = Duration.zero;
    if (status == PlayStatus.playing) {
      final from = player.current!.kind == Kind.tv ? await position() : Duration.zero;
      final wait = Stopwatch()..start();
      while (advanced < const Duration(seconds: 2) && wait.elapsed.inSeconds < 8) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        advanced = await position() - from;
      }
    }
    final ok = player.status == PlayStatus.playing && advanced >= const Duration(seconds: 1);
    final size = player.video?.value.size;
    write([
      ok ? 'OK' : 'BAD', s.kind.name, s.country, s.latin.isEmpty ? s.name : s.latin, '${status.name}/${player.status.name}', opened,
      advanced.inMilliseconds, size == null ? '-' : '${size.width.toInt()}x${size.height.toInt()}',
      s.urls.first, errors.join(' || '),
    ]);
  }
  await player.stop();
  write(['DONE']);
}
