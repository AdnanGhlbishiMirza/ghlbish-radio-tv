import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import '../models/station.dart';

/// Plays radio inside a media service, so it continues with the screen off and
/// can be controlled from the notification, the lock screen and headsets.
class RadioHandler extends BaseAudioHandler {
  RadioHandler() {
    player.playbackEventStream.listen((_) => _publish(), onError: (_) => _publish());
    player.playingStream.listen((_) => _publish());
  }

  final player = AudioPlayer(useProxyForRequestHeaders: false);

  String _subtitle = '';

  /// Reloads the stream. Set by the player controller, which knows the backup links.
  Future<void> Function()? onResume;
  Future<void> Function()? onStop;

  Future<void> configureSession() async =>
      (await AudioSession.instance).configure(const AudioSessionConfiguration.music());

  /// Completes once the stream is ready, or throws if it can't be opened.
  Future<void> open(Station station, String url, {required String title, required String subtitle}) async {
    _subtitle = subtitle;
    mediaItem.add(MediaItem(id: station.id, title: title, artist: subtitle, isLive: true, artUri: await _art(station.logo)));
    final uri = Uri.parse(url);
    final headers = station.headers.isEmpty ? null : station.headers;
    await player.setAudioSource(
      station.hls ? HlsAudioSource(uri, headers: headers) : AudioSource.uri(uri, headers: headers),
    );
  }

  /// Puts what is playing under the station's name in the notification; null brings back the usual line.
  void showText(String? text) {
    final item = mediaItem.value;
    final line = text ?? _subtitle;
    if (item != null && item.artist != line) mediaItem.add(item.copyWith(artist: line));
  }

  /// The notification reads pictures from files, so a shipped logo is copied out of the app once.
  static Future<Uri?> _art(String logo) async {
    if (logo.isEmpty) return null;
    if (!logo.startsWith('assets/')) return Uri.tryParse(logo);
    try {
      final file = File('${(await getTemporaryDirectory()).path}/${logo.split('/').last}');
      if (!await file.exists()) await file.writeAsBytes((await rootBundle.load(logo)).buffer.asUint8List(), flush: true);
      return file.uri;
    } on Exception {
      return null; // Radio matters more than its picture.
    }
  }

  @override
  Future<void> play() async {
    // A paused live stream is stale, so resuming means joining it again.
    await onResume?.call();
  }

  @override
  Future<void> pause() => player.pause();

  @override
  Future<void> stop() async {
    await onStop?.call();
    await halt();
  }

  Future<void> halt() async {
    await player.stop();
    await super.stop();
  }

  void _publish() {
    playbackState.add(PlaybackState(
      controls: [player.playing ? MediaControl.pause : MediaControl.play, MediaControl.stop],
      androidCompactActionIndices: const [0, 1],
      processingState: switch (player.processingState) {
        ProcessingState.idle => AudioProcessingState.idle,
        ProcessingState.loading => AudioProcessingState.loading,
        ProcessingState.buffering => AudioProcessingState.buffering,
        ProcessingState.ready => AudioProcessingState.ready,
        ProcessingState.completed => AudioProcessingState.completed,
      },
      playing: player.playing,
    ));
  }
}
