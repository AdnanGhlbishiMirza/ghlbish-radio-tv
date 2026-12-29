import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:live_player/cast/cast_media.dart';
import 'package:live_player/cast/cast_message.dart';
import 'package:live_player/cast/cast_session.dart';
import 'package:live_player/models/station.dart';
import 'package:live_player/player/live_player.dart';

import 'fake_tv.dart';

Station _station(Kind kind, List<String> urls) => Station(id: urls.first, name: urls.first, kind: kind, urls: urls);

/// Plain, since encryption is not what is tested here.
Future<Socket> _plain(String host, int port) => Socket.connect(host, port);

Future<void> _until(bool Function() done, {String? reason}) async {
  final watch = Stopwatch()..start();
  while (!done()) {
    if (watch.elapsed > const Duration(seconds: 5)) fail('Did not happen: $reason');
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('messages', () {
    test('match the bytes of the official protobuf', () {
      const message = CastMessage('sender-0', 'receiver-0', 'urn:x', '{"type":"PING"}');
      final hex = [for (final b in message.encode()) b.toRadixString(16).padLeft(2, '0')].join();
      expect(hex, goldenPing);
    });

    test('survive being cut anywhere, with long and non-Latin text', () {
      final sent = [
        const CastMessage('a', 'b', 'n', '{}'),
        CastMessage('a', 'b', 'n', '{"t":"${'كوردستان ' * 200}"}'),
        const CastMessage('a', 'b', 'n', 'not json'),
      ];
      final bytes = Uint8List.fromList([for (final m in sent) ...m.encode()]);
      for (final size in [1, 3, 7, 1000, bytes.length]) {
        final reader = CastMessageReader();
        final got = [
          for (var at = 0; at < bytes.length; at += size)
            ...reader.add(bytes.sublist(at, at + size > bytes.length ? bytes.length : at + size)),
        ];
        expect([for (final m in got) m.payload], [for (final m in sent) m.payload], reason: 'pieces of $size');
      }
    });

    test('refuses nonsense instead of waiting for it', () {
      expect(() => CastMessageReader().add([0xff, 0xff, 0xff, 0xff, 1]), throwsFormatException);
    });
  });

  group('what the TV is told about a stream', () {
    Future<CastMedia> of(Map<String, (String, String)> web, {Kind kind = Kind.tv}) {
      final url = web.keys.first;
      final client = MockClient((request) async {
        final page = web['${request.url}'];
        return page == null
            ? http.Response('', 404)
            : http.Response(page.$2, 200, headers: {'content-type': page.$1});
      });
      return CastMedia.of(_station(kind, [url]), url, client);
    }

    test('radio by its type', () async {
      expect((await of({'http://r/1': ('audio/mpeg', 'x' * 99)}, kind: Kind.radio)).contentType, 'audio/mpeg');
      expect((await of({'http://r/1': ('audio/aacp', 'x' * 99)}, kind: Kind.radio)).contentType, 'audio/aac');
      expect((await of({'http://r/1': ('text/plain', '#EXTM3U\n#EXTINF:4,\na.ts')}, kind: Kind.radio)).contentType, CastMedia.hls);
    });

    test('HLS by how it is packed', () async {
      const master = '#EXTM3U\n#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="a",URI="audio.m3u8"\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=1\r\nvideo.m3u8\n';
      const ts = '#EXTM3U\n#EXTINF:4,\n1.ts\n', mp4 = '#EXTM3U\n#EXT-X-MAP:URI="i.mp4"\n#EXTINF:4,\n1.m4s\n';
      const type = 'application/x-mpegURL';
      Future<(String?, String?)> formats(String video, String audio) async {
        final media = await of({'http://t/m.m3u8': (type, master), 'http://t/video.m3u8': (type, video), 'http://t/audio.m3u8': (type, audio)});
        expect(media.contentType, CastMedia.hls);
        return (media.videoFormat, media.audioFormat);
      }

      expect(await formats(ts, ts), (null, null));
      expect(await formats(mp4, mp4), ('fmp4', 'fmp4'));
      expect(await formats(ts, '#EXTM3U\n#EXTINF:4,\n1.aac?x=1\n'), (null, 'aac'));
    });

    test('a stream the phone cannot look at is still tried', () async {
      final client = MockClient((_) async => throw http.ClientException('no'));
      Future<String> type(Kind kind) async => (await CastMedia.of(_station(kind, ['http://x']), 'http://x', client)).contentType;
      expect(await type(Kind.radio), 'audio/mpeg');
      expect(await type(Kind.tv), CastMedia.hls);
    });
  });

  group('playing on a TV', () {
    late FakeTv tv;
    late LivePlayer player;
    late CastDevice device;

    setUp(() async {
      tv = await FakeTv.start();
      device = CastDevice(id: 'tv', name: 'Living room', host: '127.0.0.1', port: tv.port);
      player = LivePlayer(null, client: MockClient((_) async => http.Response('', 404)));
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('app.bathmubashir/window'), (_) async => null);
    });
    tearDown(() async {
      await player.stop();
      await player.disconnectTv();
      await tv.close();
    });

    Future<void> connect() async => expect(await player.connectTv(device, through: CastSession(device, connector: _plain)), isTrue);

    test('opens the picked station there, live, and says what it is', () async {
      player.describe = (s) => ('Title', 'Line', '');
      await connect();
      expect(player.tv!.volume, 0.4);
      await player.play(_station(Kind.tv, ['https://a/1.m3u8']));
      expect((player.status, player.video), (PlayStatus.playing, null));
      expect(tv.loaded.single, {
        'contentId': 'https://a/1.m3u8',
        'contentUrl': 'https://a/1.m3u8',
        'contentType': CastMedia.hls,
        'streamType': 'LIVE',
        'metadata': {'metadataType': 0, 'title': 'Title', 'subtitle': 'Line'},
      });
    });

    test('goes on to the next link, and ends in failure when none works', () async {
      await connect();
      await player.play(_station(Kind.tv, ['https://broken/1', 'https://good/2']));
      expect((player.status, tv.loaded.length), (PlayStatus.playing, 2));
      await player.play(_station(Kind.tv, ['https://broken/3']));
      expect((player.status, tv.loaded.length), (PlayStatus.failed, 3));
      await player.play(_station(Kind.radio, ['https://good/4']));
      expect(player.status, PlayStatus.playing, reason: 'the TV is still there for another station');
    });

    test('next, pause and resume act on the TV', () async {
      final a = _station(Kind.radio, ['https://a/']), b = _station(Kind.radio, ['https://b/']);
      await connect();
      await player.play(a, among: [a, b]);
      await player.skip(1);
      expect((player.current!.id, player.status), (b.id, PlayStatus.playing));
      await player.pause();
      await _until(() => tv.asked.contains('PAUSE'));
      expect(player.status, PlayStatus.paused);
      await player.resume();
      expect((player.status, tv.loaded.length), (PlayStatus.playing, 3), reason: 'resuming joins the live stream again');
    });

    test('skipping fast ends on the last station', () async {
      final all = [for (final n in ['a', 'b', 'c']) _station(Kind.radio, ['https://$n/'])];
      await connect();
      await player.play(all[0], among: all);
      await Future.wait([player.skip(1), player.skip(1)]);
      await _until(() => player.status == PlayStatus.playing, reason: 'playing');
      expect((player.current!.id, tv.loaded.last['contentId']), (all[2].id, 'https://c/'));
    });

    test('follows the remote control of the TV', () async {
      await connect();
      await player.play(_station(Kind.tv, ['https://a/']));
      tv.change('PAUSED');
      await _until(() => player.status == PlayStatus.paused);
      tv.change('PLAYING');
      await _until(() => player.status == PlayStatus.playing);
      tv.change('BUFFERING');
      await _until(() => player.status == PlayStatus.loading);
    });

    test('a stream that breaks on the TV is opened again once', () async {
      await connect();
      await player.play(_station(Kind.tv, ['https://a/']));
      tv.change('IDLE', idleReason: 'ERROR');
      await _until(() => tv.loaded.length == 2 && player.status == PlayStatus.playing);
      tv.change('IDLE', idleReason: 'ERROR');
      await _until(() => player.status == PlayStatus.failed);
    });

    test('volume goes both ways', () async {
      await connect();
      player.setTvVolume(0.7);
      await _until(() => tv.volume == 0.7);
      expect(player.tv!.volume, 0.7);
    });

    test('a short loss of the network goes unnoticed', () async {
      await connect();
      await player.play(_station(Kind.tv, ['https://a/']));
      tv.dropConnections();
      await _until(() => tv.connections == 2);
      tv.change('PAUSED');
      await _until(() => player.status == PlayStatus.paused, reason: 'it hears the TV again');
      expect(tv.loaded.length, 1, reason: 'the picture was never interrupted');
      await player.resume();
      expect(player.status, PlayStatus.playing);
    });

    test('says so when another app takes the TV', () async {
      final lost = <String>[];
      player.onTvLost = lost.add;
      await connect();
      await player.play(_station(Kind.tv, ['https://a/']));
      tv.takeOver();
      await _until(() => lost.isNotEmpty);
      expect((lost.single, player.tv, player.status), ('Living room', null, PlayStatus.paused));
    });

    test('stopping leaves the TV connected; leaving closes the player there', () async {
      await connect();
      await player.play(_station(Kind.tv, ['https://a/']));
      await player.stop();
      await _until(() => tv.asked.contains('STOP web-1'));
      expect(player.tv, isNotNull);
      await player.disconnectTv();
      await _until(() => !tv.running);
      expect(player.tv, isNull);
    });

    test('a TV that is off, or that never answers, is reported', () async {
      final off = CastDevice(id: 'x', name: 'x', host: '127.0.0.1', port: 1);
      expect(await player.connectTv(off, through: CastSession(off, connector: _plain)), isFalse);
      tv.silent = true;
      final session = CastSession(device, connector: _plain, patience: const Duration(milliseconds: 200));
      await expectLater(session.connect(), throwsA(isA<TimeoutException>()));
      expect(player.connecting, isNull);
    });
  });
}

const goldenPing = '000000320800120873656e6465722d301a0a72656365697665722d30220575726e3a782800320f7b2274797065223a2250494e47227d';
