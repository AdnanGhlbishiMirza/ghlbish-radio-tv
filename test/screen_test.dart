import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:live_player/models/station.dart';
import 'package:live_player/player/live_player.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

/// Opens every link except those containing "broken".
class _FakeVideo extends VideoPlayerPlatform {
  final _events = <int, StreamController<VideoEvent>>{};
  final calls = <String>[];
  VideoViewType? viewType;
  Duration length = const Duration(hours: 1);

  void send(VideoEvent event) => _events.values.last.add(event);

  @override
  Future<void> init() async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    final id = _events.length;
    viewType = options.viewType;
    final events = _events[id] = StreamController<VideoEvent>();
    if (options.dataSource.uri!.contains('broken')) {
      events.addError(PlatformException(code: 'broken', message: 'broken'));
    } else {
      events.add(
        VideoEvent(eventType: VideoEventType.initialized, duration: length, size: const Size(16, 9)),
      );
    }
    return id;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => _events[playerId]!.stream;
  @override
  Future<void> play(int playerId) async => calls.add('play');
  @override
  Future<void> pause(int playerId) async => calls.add('pause');
  @override
  Future<void> setLooping(int playerId, bool looping) async {}
  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}
  @override
  Future<void> setVolume(int playerId, double volume) async {}
  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}
  @override
  Future<void> seekTo(int playerId, Duration position) async {}
  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;
  @override
  Future<void> dispose(int playerId) async {}
}

Station _station(Kind kind, String url) => Station(id: url, name: url, kind: kind, urls: [url]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final told = <bool>[];

  setUp(() {
    told.clear();
    VideoPlayerPlatform.instance = _FakeVideo();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('app.bathmubashir/window'),
      (call) async {
        if (call.method == 'tvShowing') told.add(call.arguments as bool);
        return null;
      },
    );
  });

  test('the screen stays on while TV plays, and may sleep when it is paused or closed', () async {
    final player = LivePlayer(null);
    await player.play(_station(Kind.tv, 'https://a.tv/live.m3u8'));
    expect(player.status, PlayStatus.playing);
    expect(told, [true]);
    await player.pause();
    expect(told, [true, false]);
    await player.resume();
    expect(told, [true, false, true]);
    await player.play(_station(Kind.tv, 'https://b.tv/live.m3u8'));
    expect(told, [true, false, true], reason: 'changing channel must not let it sleep');
    await player.stop();
    expect(told, [true, false, true, false]);
  });

  test('a channel that waits for data is loading, not paused', () async {
    final video = VideoPlayerPlatform.instance as _FakeVideo;
    final player = LivePlayer(null);
    await player.play(_station(Kind.tv, 'https://a.tv/live.m3u8'));
    video.send(VideoEvent(eventType: VideoEventType.bufferingStart));
    video.send(VideoEvent(eventType: VideoEventType.isPlayingStateUpdate, isPlaying: false));
    await Future<void>.delayed(Duration.zero);
    expect(player.status, PlayStatus.loading);
    expect(told, [true]);
    video.send(VideoEvent(eventType: VideoEventType.bufferingEnd));
    video.send(VideoEvent(eventType: VideoEventType.isPlayingStateUpdate, isPlaying: true));
    await Future<void>.delayed(Duration.zero);
    expect(player.status, PlayStatus.playing);
    expect(told.last, isTrue);
  });

  test('the screen may sleep when a channel fails', () async {
    final player = LivePlayer(null);
    await player.play(_station(Kind.tv, 'https://broken.tv/live.m3u8'));
    expect(player.status, PlayStatus.failed);
    expect(told, [true, false]);
  });

  test('next and previous go round the list the station was picked from, within its kind', () async {
    final a = _station(Kind.tv, 'https://a.tv/x.m3u8'), b = _station(Kind.tv, 'https://b.tv/x.m3u8');
    final radio = _station(Kind.radio, 'https://r.fm/x');
    final player = LivePlayer(null);
    await player.play(a, among: [a, radio, b]);
    expect(player.canSkip, isTrue);
    await player.skip(1);
    expect((player.current!.id, player.status), (b.id, PlayStatus.playing), reason: 'radio is passed over');
    await player.skip(1);
    expect(player.current!.id, a.id);
    await player.skip(-1);
    expect(player.current!.id, b.id);
    player.forget(a.id);
    expect(player.canSkip, isFalse);
    await player.play(a);
    expect(player.canSkip, isFalse);
  });

  test('skipping gets past a channel that does not open', () async {
    final a = _station(Kind.tv, 'https://a.tv/x.m3u8'), bad = _station(Kind.tv, 'https://broken.tv/x.m3u8');
    final c = _station(Kind.tv, 'https://c.tv/x.m3u8');
    final player = LivePlayer(null);
    await player.play(a, among: [a, bad, c]);
    await player.skip(1);
    expect(player.status, PlayStatus.failed);
    await player.skip(1);
    expect((player.current!.id, player.status), (c.id, PlayStatus.playing));
  });

  test('pressing next twice quickly ends on the second station', () async {
    final all = [for (final n in ['a', 'b', 'c']) _station(Kind.tv, 'https://$n.tv/x.m3u8')];
    final player = LivePlayer(null);
    await player.play(all[0], among: all);
    await Future.wait([player.skip(1), player.skip(1)]);
    expect((player.current!.id, player.status), (all[2].id, PlayStatus.playing));
  });

  // Playing needs real time, the timer the test's own.
  testWidgets('the sleep timer stops the station, and outlasts changing it', (tester) async {
    final a = _station(Kind.tv, 'https://a.tv/x.m3u8'), b = _station(Kind.tv, 'https://b.tv/x.m3u8');
    final player = LivePlayer(null);
    await tester.runAsync(() => player.play(a, among: [a, b]));
    player.setSleepTimer(const Duration(minutes: 30));
    await tester.pump(const Duration(minutes: 20));
    expect(player.sleepLeft, const Duration(minutes: 10));
    await tester.runAsync(() => player.skip(1));
    await tester.pump(const Duration(minutes: 9));
    expect((player.current!.id, player.status), (b.id, PlayStatus.playing));
    await tester.pump(const Duration(minutes: 1));
    expect((player.current, player.status, player.sleepLeft), (null, PlayStatus.idle, null));
    expect(told.last, isFalse, reason: 'the screen may sleep too');
  });

  testWidgets('a sleep timer turned off, set again or left by closing the station does not stop it', (tester) async {
    final a = _station(Kind.tv, 'https://a.tv/x.m3u8');
    final player = LivePlayer(null);
    await tester.runAsync(() => player.play(a));
    player.setSleepTimer(const Duration(minutes: 5));
    player.setSleepTimer(null);
    await tester.pump(const Duration(minutes: 6));
    expect(player.status, PlayStatus.playing);
    player.setSleepTimer(const Duration(minutes: 5));
    player.setSleepTimer(const Duration(minutes: 15));
    await tester.pump(const Duration(minutes: 6));
    expect(player.status, PlayStatus.playing);
    await tester.runAsync(() => player.stop());
    await tester.runAsync(() => player.play(a));
    await tester.pump(const Duration(minutes: 20));
    expect(player.status, PlayStatus.playing);
    await tester.runAsync(() => player.stop());
  });

  test('a sleep timer held back while the phone slept does not stop what is started after it', () async {
    var now = DateTime(2026);
    await withClock(Clock(() => now), () async {
      final a = _station(Kind.tv, 'https://a.tv/x.m3u8');
      final player = LivePlayer(null);
      await player.play(a);
      player.setSleepTimer(const Duration(minutes: 5));
      await player.pause();
      now = now.add(const Duration(hours: 8));
      await player.resume();
      expect((player.status, player.sleepLeft), (PlayStatus.playing, null));
      await player.stop();
    });
  });

  test('radio leaves the screen alone', () async {
    final player = LivePlayer(null);
    await player.play(_station(Kind.radio, 'https://a.fm/live.mp3'));
    expect(told, isEmpty);
  });

  Future<void> tellHidden(bool hidden) => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .handlePlatformMessage(
        'app.bathmubashir/window',
        const StandardMethodCodec().encodeMethodCall(MethodCall('hidden', hidden)),
        (_) {},
      );

  test('on iOS, TV left without a floating window pauses and continues on return', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final video = VideoPlayerPlatform.instance as _FakeVideo;
    final player = LivePlayer(null);
    await player.play(_station(Kind.tv, 'https://a.tv/live.m3u8'));
    expect(video.viewType, VideoViewType.platformView);
    video.calls.clear();
    await tellHidden(true);
    expect(video.calls, ['pause']);
    await tellHidden(false);
    expect(video.calls, ['pause', 'play']);
  });

  test('on iOS, TV the user paused stays paused on return', () async {
    final video = VideoPlayerPlatform.instance as _FakeVideo;
    final player = LivePlayer(null);
    await player.play(_station(Kind.tv, 'https://a.tv/live.m3u8'));
    await player.pause();
    video.calls.clear();
    await tellHidden(true);
    await tellHidden(false);
    expect(video.calls, isEmpty);
  });

  for (final length in [Duration.zero, const Duration(milliseconds: -9223372036854775)]) {
    test('a live channel without a length ($length) keeps playing', () async {
      final video = VideoPlayerPlatform.instance as _FakeVideo;
      video.length = length;
      final player = LivePlayer(null);
      await player.play(_station(Kind.tv, 'https://a.tv/live.m3u8'));
      final playing = player.video;
      await Future<void>.delayed(const Duration(milliseconds: 700));
      expect(playing!.value.isCompleted, isTrue, reason: 'the video player mistakes it for finished');
      expect(player.status, PlayStatus.playing);
      expect(player.video, same(playing), reason: 'it must not be opened again');
      await player.stop();
    });
  }
}
