import 'dart:async';

import 'package:audio_service/audio_service.dart' show AudioProcessingState;
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:video_player/video_player.dart';

import '../cast/tv.dart';
import '../data/stream_text.dart';
import '../models/station.dart';
import 'radio_handler.dart';

enum PlayStatus { idle, loading, playing, paused, failed }

/// Plays one station at a time: radio through [RadioHandler], TV through a video player.
/// While connected to a TV, everything goes there instead.
/// Tries each of a station's links in turn, and rejoins once if a running stream drops.
class LivePlayer extends ChangeNotifier {
  LivePlayer(this._radio, {http.Client? client}) : _client = client ?? http.Client() {
    _radio?.onResume = resume;
    _radio?.onPause = pause;
    _radio?.onSkip = skip;
    _radio?.onStop = () async {
      tv?.stop();
      await _reset();
    };
    _radio?.onVolume = (level) => setTvVolume(level);
    _radio?.player.playerStateStream.listen(_onRadioState);
    _radio?.player.icyMetadataStream.listen((data) => showStreamText(data?.info?.title));
    _radio?.player.errorStream.listen((_) {
      if (tv == null) _onDropped(_session);
    });
    _native.setMethodCallHandler((call) async {
      if (call.method == 'pip') {
        inPip = call.arguments as bool;
        notifyListeners();
      } else if (call.method == 'hidden') {
        await _onHidden(call.arguments as bool);
      }
    });
  }

  static const _native = MethodChannel('app.bathmubashir/window');
  static const _openTimeout = Duration(seconds: 20);

  final RadioHandler? _radio;
  final http.Client _client;

  /// Text for the media notification and the car, in the interface language.
  (String title, String subtitle, String failed) Function(Station) describe = (s) => (s.name, '', '');

  Station? current;

  /// The list [current] was picked from, which previous and next move through.
  List<Station> _among = const [];
  PlayStatus status = PlayStatus.idle;
  VideoPlayerController? video;
  bool inPip = false;

  /// The TV that plays instead of the phone.
  TvSession? tv;

  /// The TV being connected to.
  TvDevice? connecting;

  /// Called when the TV leaves without having been asked to.
  void Function(String name)? onTvLost;

  /// The song or programme the radio stream names, if it does.
  String? nowPlaying;

  Timer? _sleep;
  DateTime? _sleepAt;

  /// Time until the sleep timer stops the station; null when it is off.
  Duration? get sleepLeft {
    final left = _sleepAt?.difference(clock.now());
    return left != null && left.isNegative ? Duration.zero : left;
  }

  /// Stops the station after [after], on the TV as well; null turns the timer off.
  void setSleepTimer(Duration? after) {
    _sleep?.cancel();
    _sleep = after == null ? null : Timer(after, stop);
    _sleepAt = after == null ? null : clock.now().add(after);
    notifyListeners();
  }

  /// While paused the phone may sleep and hold the timer back. Its time has then passed,
  /// and it must not stop what the user has just started.
  void _dropLateSleep() {
    if (sleepLeft == Duration.zero) setSleepTimer(null);
  }

  /// Raised whenever playback restarts, so that late answers from an older attempt are ignored.
  int _session = 0;
  bool _opening = false;
  bool _rejoined = false;
  bool _tvShowing = false;
  bool _pausedByHiding = false;

  /// iOS says when TV is left without a floating window, since only it knows whether one opened.
  Future<void> _onHidden(bool hidden) async {
    final video = this.video;
    if (hidden) {
      _pausedByHiding = video?.value.isPlaying ?? false;
      if (_pausedByHiding) await video?.pause();
    } else if (_pausedByHiding) {
      _pausedByHiding = false;
      await video?.play();
    }
  }

  @visibleForTesting
  void showStreamText(String? raw) {
    final station = current;
    // Text that arrives while a link is opening may belong to the one before it; _start asks again.
    if (_opening) return;
    final text = station?.kind == Kind.radio ? streamText(raw, station!) : null;
    if (text == nowPlaying) return;
    nowPlaying = text;
    _radio?.showText(text);
    notifyListeners();
  }

  /// Previous and next stay with the same kind: radio in the car must not turn into TV.
  List<Station> get neighbours => [for (final s in _among) if (s.kind == current?.kind) s];
  bool get canSkip => neighbours.length > 1;

  /// Moves [step] stations along the list, and round to the other end after the last one.
  Future<void> skip(int step) async {
    final list = neighbours;
    final at = list.indexWhere((s) => s.id == current?.id);
    if (list.length < 2 || at < 0) return;
    await play(list[(at + step) % list.length], among: _among);
  }

  /// [among] is the list the station was picked from.
  Future<void> play(Station station, {List<Station> among = const []}) async {
    _dropLateSleep();
    _among = among.any((s) => s.id == station.id) ? among : [station, ...among];
    if (station.id == current?.id && (status == PlayStatus.playing || status == PlayStatus.loading)) {
      _tellRadio();
      notifyListeners();
      return;
    }
    current = station;
    _rejoined = false;
    if (station.kind == Kind.radio) unawaited(_tellNative('askNotifications'));
    await _start();
  }

  Future<void> resume() async {
    if (current == null) return;
    _dropLateSleep();
    _rejoined = false;
    await _start();
  }

  Future<void> pause() async {
    if (status == PlayStatus.loading) {
      _session++;
      _opening = false;
      await _closeVideo();
      await _radio?.player.stop();
      tv?.stop();
    } else if (tv != null) {
      tv?.pause();
    } else {
      await video?.pause();
      await _radio?.player.pause();
    }
    _setStatus(PlayStatus.paused);
  }

  Future<void> toggle() =>
      status == PlayStatus.playing || status == PlayStatus.loading ? pause() : resume();

  /// Moves what is playing, and everything after it, to [device]. False if it can't be reached.
  Future<bool> connectTv(TvDevice device, {TvSession? through}) async {
    if (connecting != null) return false;
    connecting = device;
    notifyListeners();
    final another = tv != null;
    await _leaveTv();
    final session = through ?? device.session();
    try {
      await session.connect();
    } on Exception catch (e) {
      debugPrint('Could not connect to ${device.name}: $e');
      connecting = null;
      if (another && current != null) _setStatus(PlayStatus.paused);
      notifyListeners();
      return false;
    }
    connecting = null;
    tv = session
      ..onState = _onTvState
      ..onClosed = _onTvClosed
      ..onVolume = _onTvVolume;
    _radio?.showTvVolume(session.volume ?? 0.5);
    if (current != null && status != PlayStatus.paused) {
      _rejoined = false;
      unawaited(_start());
    } else {
      // Paused here; the TV waits for play.
      await _closeVideo();
      await _radio?.player.stop();
    }
    unawaited(_tellNative('askNotifications'));
    notifyListeners();
    return true;
  }

  /// Leaves the TV, and carries on playing here if it was playing there.
  Future<void> disconnectTv() async {
    final wasPlaying = status == PlayStatus.playing || status == PlayStatus.loading;
    if (tv == null) return;
    await _leaveTv();
    if (current != null && wasPlaying) {
      _rejoined = false;
      await _start();
    } else if (current?.kind == Kind.tv) {
      await _radio?.halt();
    }
    notifyListeners();
  }

  Future<void> _leaveTv() async {
    final session = tv;
    if (session == null) return;
    tv = null;
    _keepWifi();
    _session++;
    _opening = false;
    session
      ..onState = null
      ..onClosed = null
      ..onVolume = null;
    _radio?.showTvVolume(null);
    await session.close();
  }

  void setTvVolume(double level) {
    tv?.setVolume(level);
    if (tv?.volume case final level?) _onTvVolume(level);
  }

  void _onTvVolume(double level) {
    _radio?.showTvVolume(level);
    notifyListeners();
  }

  void _onTvState(CastState state) {
    if (_opening || current == null || status == PlayStatus.failed) return;
    switch (state) {
      case CastState.loading:
        _setStatus(PlayStatus.loading);
      case CastState.playing:
        _setStatus(PlayStatus.playing);
      case CastState.paused:
        _setStatus(PlayStatus.paused);
      case CastState.ended:
        // Our own pause ends streams that can't be paused; a remote control can end any of them.
        _setStatus(PlayStatus.paused);
      case CastState.failed:
        _onDropped(_session);
    }
  }

  void _onTvClosed() {
    final name = tv?.device.name;
    tv = null;
    _keepWifi();
    _session++;
    _opening = false;
    _radio?.showTvVolume(null);
    if (current != null) _setStatus(PlayStatus.paused);
    if (current?.kind == Kind.tv) unawaited(_radio?.halt());
    notifyListeners();
    if (name != null) onTvLost?.call(name);
  }

  Future<void> stop() async {
    tv?.stop();
    await _reset();
    await _radio?.halt();
  }

  /// Swaps in the edited version of a station, reopening it if it is the one being played.
  Future<void> replace(Station station) async {
    _among = [for (final s in _among) s.id == station.id ? station : s];
    final before = current;
    if (before?.id != station.id) return;
    current = station;
    if (listEquals(before!.urls, station.urls) && before.kind == station.kind) {
      notifyListeners();
    } else {
      await _start();
    }
  }

  /// Leaves a deleted station out of previous and next.
  void forget(String id) {
    _among = [for (final s in _among) if (s.id != id) s];
    _tellRadio();
  }

  Future<void> _start() async {
    final session = ++_session;
    final station = current!;
    _opening = true;
    nowPlaying = null;
    if (station.kind == Kind.radio || tv != null) {
      final (title, subtitle, _) = describe(station);
      unawaited(_radio?.announce(station, title: title, subtitle: subtitle));
    }
    _setStatus(PlayStatus.loading);
    // Also when it was loading already, as the way to skip may have changed.
    notifyListeners();
    await _closeVideo();
    if (station.kind == Kind.tv && tv == null) {
      await _radio?.halt();
    } else {
      await _radio?.player.stop();
    }
    for (final url in station.urls) {
      if (session != _session) return;
      try {
        await switch (tv) {
          final tv? => _openOnTv(tv, station, url, session),
          null when station.kind == Kind.tv => _openVideo(station, url, session),
          null => _openRadio(station, url, session),
        };
        if (session == _session) {
          _opening = false;
          if (station.kind == Kind.radio && tv == null) showStreamText(_radio?.player.icyMetadata?.info?.title);
        }
        return;
      } on Exception catch (e) {
        debugPrint('Could not play $url: $e');
      }
    }
    if (session != _session) return;
    _opening = false;
    _setStatus(PlayStatus.failed);
  }

  Future<void> _openRadio(Station station, String url, int session) async {
    final radio = _radio;
    if (radio == null) throw PlatformException(code: 'no-radio');
    await radio.open(station, url).timeout(_openTimeout);
    if (session != _session) return;
    // play() only completes when playback ends.
    unawaited(radio.player.play().catchError((_) {}));
    _setStatus(PlayStatus.playing);
  }

  Future<void> _openOnTv(TvSession tv, Station station, String url, int session) async {
    final (title, subtitle, _) = describe(station);
    await tv.open(station, url, _client, title: title, subtitle: subtitle);
    if (session == _session) _setStatus(PlayStatus.playing);
  }

  Future<void> _openVideo(Station station, String url, int session) async {
    final hls = station.hls || url.toLowerCase().contains('.m3u8');
    // The floating window on iOS needs a native video view, and must be allowed to outlive the app's screen.
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    final controller = VideoPlayerController.networkUrl(
      Uri.parse(url),
      formatHint: hls ? VideoFormat.hls : null,
      httpHeaders: station.headers,
      viewType: ios ? VideoViewType.platformView : VideoViewType.textureView,
      videoPlayerOptions: ios ? VideoPlayerOptions(allowBackgroundPlayback: true) : null,
    );
    try {
      await controller.initialize().timeout(_openTimeout);
    } catch (_) {
      unawaited(controller.dispose());
      rethrow;
    }
    if (session != _session) {
      await controller.dispose();
      return;
    }
    video = controller;
    controller.addListener(() => _onVideoValue(controller, session));
    await controller.play();
    _setStatus(PlayStatus.playing);
  }

  void _onVideoValue(VideoPlayerController controller, int session) {
    if (session != _session || _opening) return;
    final value = controller.value;
    // iOS gives a live stream no length, which the video player then takes for one that has just ended.
    final ended = value.isCompleted && value.duration > const Duration(seconds: 1);
    if (value.hasError || ended) {
      _onDropped(session);
    } else if (value.isBuffering) {
      // Android also reports "not playing" while it waits for data.
      _setStatus(PlayStatus.loading);
    } else if (value.isPlaying) {
      _setStatus(PlayStatus.playing);
    } else {
      _setStatus(PlayStatus.paused);
    }
  }

  void _onRadioState(PlayerState state) {
    if (_opening || tv != null || current?.kind != Kind.radio || status == PlayStatus.failed) return;
    if (state.processingState == ProcessingState.completed) {
      _onDropped(_session);
    } else if (!state.playing) {
      _setStatus(PlayStatus.paused);
    } else {
      final ready = state.processingState == ProcessingState.ready;
      _setStatus(ready ? PlayStatus.playing : PlayStatus.loading);
    }
  }

  void _onDropped(int session) {
    if (session != _session || _opening || current == null) return;
    if (_rejoined) {
      _session++;
      _setStatus(PlayStatus.failed);
    } else {
      _rejoined = true;
      unawaited(_start());
    }
  }

  Future<void> _reset() async {
    setSleepTimer(null);
    _session++;
    _opening = false;
    current = null;
    nowPlaying = null;
    _setStatus(PlayStatus.idle);
    await _closeVideo();
  }

  Future<void> _closeVideo() async {
    final old = video;
    if (old == null) return;
    video = null;
    // Let the screen drop the old picture before its player goes away.
    notifyListeners();
    await old.dispose();
  }

  void _setStatus(PlayStatus next) {
    final tvActive = tv == null && current?.kind == Kind.tv && (next == PlayStatus.playing || next == PlayStatus.loading);
    if (tvActive != _tvShowing) {
      _tvShowing = tvActive;
      unawaited(_tellNative('tvShowing', tvActive));
    }
    if (status == next) return;
    status = next;
    _keepWifi();
    _tellRadio();
    notifyListeners();
  }

  bool _wifiKept = false;

  /// The phone hands the stream on to some TVs, also while its screen is off.
  void _keepWifi() {
    final keep = (tv?.device.viaPhone ?? false) && (status == PlayStatus.playing || status == PlayStatus.loading);
    if (keep == _wifiKept) return;
    _wifiKept = keep;
    unawaited(_tellNative('keepWifi', keep));
  }

  /// Keeps the notification, lock screen and car in step. TV has none on the phone, but one on a TV,
  /// where it also keeps the app connected with the screen off.
  void _tellRadio() {
    final station = current;
    if (station?.kind != Kind.radio && tv == null) return;
    final (state, playing) = switch (status) {
      PlayStatus.idle => (AudioProcessingState.idle, false),
      PlayStatus.loading => (AudioProcessingState.buffering, true),
      PlayStatus.playing => (AudioProcessingState.ready, true),
      PlayStatus.paused => (AudioProcessingState.ready, false),
      PlayStatus.failed => (AudioProcessingState.error, false),
    };
    final error = status == PlayStatus.failed ? describe(station!).$3 : null;
    _radio?.show(state, playing: playing, canSkip: canSkip, error: error);
  }

  Future<void> _tellNative(String method, [Object? argument]) async {
    try {
      await _native.invokeMethod<void>(method, argument);
    } on MissingPluginException {
      // iOS has no 'askNotifications' or 'keepWifi', and tests have no native side.
    }
  }
}
