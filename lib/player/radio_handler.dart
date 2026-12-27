import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:rxdart/rxdart.dart';

import '../models/station.dart';
import 'car_menu.dart';

/// Plays radio inside a media service, so it continues with the screen off and
/// can be controlled from the notification, the lock screen, headsets and the car.
class RadioHandler extends BaseAudioHandler {
  final player = AudioPlayer(useProxyForRequestHeaders: false);

  static const _window = MethodChannel('app.bathmubashir/window');

  String _subtitle = '';

  /// Reloads the stream. Set by the player controller, which knows the backup links.
  Future<void> Function()? onResume;
  Future<void> Function()? onPause;
  Future<void> Function()? onStop;
  Future<void> Function(int step)? onSkip;
  void Function(double level)? onVolume;

  /// The car can start the app by itself and ask before the stations are loaded.
  final menu = Completer<CarMenu>();

  /// An event makes the car ask for the favourite stations again.
  final favoritesChanged = BehaviorSubject.seeded(const <String, dynamic>{});

  Future<void> configureSession() async =>
      (await AudioSession.instance).configure(const AudioSessionConfiguration.music());

  /// Names the station about to be opened.
  Future<void> announce(Station station, {required String title, required String subtitle}) async {
    _subtitle = subtitle;
    final item = MediaItem(id: station.id, title: title, artist: subtitle, isLive: true, artUri: _artUri(station.logo));
    mediaItem.add(item);
    if (item.artUri != null) return;
    final file = await _artFile(station.logo);
    final now = mediaItem.value;
    if (file != null && now?.id == station.id) mediaItem.add(now!.copyWith(artUri: file));
  }

  /// Completes once the stream is ready, or throws if it can't be opened.
  Future<void> open(Station station, String url) async {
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

  static Uri? _artUri(String logo) =>
      Platform.isAndroid ? androidLogo(logo) ?? (logo.isEmpty ? null : Uri.tryParse(logo)) : null;

  /// iOS reads pictures from files, so a shipped logo is copied out of the app once.
  static Future<Uri?> _artFile(String logo) async {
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

  /// Tells the notification, lock screen and car what is happening. Changing station counts as
  /// playing, so that the controls stay in place meanwhile.
  void show(AudioProcessingState state, {required bool playing, required bool canSkip, String? error}) {
    playbackState.add(PlaybackState(
      controls: [
        if (canSkip) MediaControl.skipToPrevious,
        playing ? MediaControl.pause : MediaControl.play,
        if (canSkip) MediaControl.skipToNext,
        MediaControl.stop,
      ],
      androidCompactActionIndices: canSkip ? const [0, 1, 2] : const [0, 1],
      processingState: state,
      playing: playing,
      errorCode: error == null ? null : 1,
      errorMessage: error,
    ));
  }

  static const _volumeSteps = 20;

  /// Turns the phone's volume buttons over to the TV; null gives them back.
  void showTvVolume(double? level) => androidPlaybackInfo.add(
    level == null
        ? LocalAndroidPlaybackInfo()
        : RemoteAndroidPlaybackInfo(
            volumeControlType: AndroidVolumeControlType.absolute,
            maxVolume: _volumeSteps,
            volume: (level * _volumeSteps).round(),
          ),
  );

  @override
  Future<void> androidSetRemoteVolume(int volumeIndex) async => onVolume?.call(volumeIndex / _volumeSteps);

  @override
  Future<void> androidAdjustRemoteVolume(AndroidVolumeDirection direction) async {
    if (androidPlaybackInfo.value case RemoteAndroidPlaybackInfo(:final volume)) {
      onVolume?.call((volume + direction.index).clamp(0, _volumeSteps) / _volumeSteps);
    }
  }

  @override
  Future<void> play() async {
    // A paused live stream is stale, so resuming means joining it again.
    if (mediaItem.value != null) return onResume?.call();
    await (await menu.future).playLast();
  }

  @override
  Future<void> pause() async => onPause?.call();

  @override
  Future<void> skipToNext() async => onSkip?.call(1);

  @override
  Future<void> skipToPrevious() async => onSkip?.call(-1);

  @override
  Future<void> stop() async {
    await onStop?.call();
    await halt();
  }

  Future<void> halt() async {
    await player.stop();
    mediaItem.add(null);
    // "Not playing" as well, or the notification and the wake lock outlive the playback.
    playbackState.add(PlaybackState());
    await super.stop();
    unawaited(_clearNotification());
  }

  /// The service lets go of its notification without removing it. Lets it do so first.
  Future<void> _clearNotification() async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (mediaItem.value != null) return;
    try {
      await _window.invokeMethod<void>('clearNotification');
    } on MissingPluginException {
      // Only Android has one.
    }
  }

  @override
  Future<List<MediaItem>> getChildren(String parentMediaId, [Map<String, dynamic>? options]) async =>
      (await menu.future).children(parentMediaId);

  @override
  ValueStream<Map<String, dynamic>> subscribeToChildren(String parentMediaId) =>
      parentMediaId == CarMenu.favorites ? favoritesChanged : super.subscribeToChildren(parentMediaId);

  @override
  Future<List<MediaItem>> search(String query, [Map<String, dynamic>? extras]) async =>
      (await menu.future).search(query);

  @override
  Future<void> playFromMediaId(String mediaId, [Map<String, dynamic>? extras]) async =>
      (await menu.future).play(mediaId);

  @override
  Future<void> playFromSearch(String query, [Map<String, dynamic>? extras]) async =>
      (await menu.future).playSearch(query);
}
