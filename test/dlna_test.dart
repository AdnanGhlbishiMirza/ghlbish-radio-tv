import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:live_player/cast/dlna_finder.dart';
import 'package:live_player/cast/dlna_session.dart';
import 'package:live_player/cast/live_source.dart';
import 'package:live_player/cast/ts.dart';
import 'package:live_player/models/station.dart';
import 'package:live_player/player/live_player.dart';

import 'fake_dlna.dart';

Station _station(Kind kind, String url) => Station(id: url, name: 'x', kind: kind, urls: [url]);

/// One packet of a transport stream.
List<int> _packet(int pid, List<int> content, {bool start = false, int count = 0}) => [
  0x47, (start ? 0x40 : 0) | pid >> 8, pid & 0xff, 0x30 | count, //
  183 - content.length, if (content.length < 183) 0, for (var i = content.length; i < 182; i++) 0xff,
  ...content,
];

/// The tables for one kind of content on number [pid], then [seconds] of it with a packet every half second.
Uint8List _ts(int pid, int type, {required double from, double seconds = 4, int fill = 1}) {
  final out = <int>[
    ..._packet(0, [0, 0, 0xb0, 13, 0, 1, 0xc1, 0, 0, 0, 1, 0xef, 0xff, 0, 0, 0, 0], start: true),
    ..._packet(0xfff, [0, 2, 0xb0, 18, 0, 1, 0xc1, 0, 0, 0xe0 | pid >> 8, pid & 0xff, 0xf0, 0, type, 0xe0 | pid >> 8, pid & 0xff, 0xf0, 0, 0, 0, 0, 0], start: true),
  ];
  for (var t = from; t < from + seconds; t += 0.5) {
    final p = (t * 90000).round();
    out.addAll(_packet(pid, [
      0, 0, 1, 0xe0, 0, 0, 0x80, 0x80, 5, //
      0x21 | p >> 29 & 0x0e, p >> 22 & 0xff, 1 | p >> 14 & 0xfe, p >> 7 & 0xff, 1 | p << 1 & 0xfe, fill, fill, //
      if (type == 0x1b) ...[0, 0, 1, 0x67, 0x64, 0, 40],
    ], start: true));
  }
  return Uint8List.fromList(out);
}

/// The number of each packet, and the time of those that start something.
List<(int, double)> _read(List<int> b) => [
  for (var i = 0; i < b.length; i += 188)
    if ((b[i + 1] & 0x1f) << 8 | b[i + 2] case final pid when pid == 0x100 || pid == 0x101)
      (pid, () {
        final p = i + 4 + 1 + b[i + 4] + 9;
        return ((b[p] >> 1 & 7) << 30 | b[p + 1] << 22 | (b[p + 2] >> 1) << 15 | b[p + 3] << 7 | b[p + 4] >> 1) / 90000;
      }()),
];

/// A station: a live playlist that grows by one piece each time it is read, or plain sound that never ends.
class _Web {
  _Web._(this._server) {
    _server.listen(_answer);
  }
  static Future<_Web> start() async => _Web._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  final HttpServer _server;
  final _reads = <String, int>{};
  bool gone = false;
  String get at => 'http://127.0.0.1:${_server.port}';
  Future<void> close() => _server.close(force: true);

  Future<void> _answer(HttpRequest request) async {
    final response = request.response, path = request.uri.path;
    if (gone) {
      response.statusCode = 404;
    } else if (path == '/apart.m3u8') {
      response.write('#EXTM3U\n#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="a",NAME="x",DEFAULT=YES,URI="a.m3u8"\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=9000000,RESOLUTION=1920x1080,AUDIO="a"\nheavy.m3u8\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=5000000,RESOLUTION=1920x1080,FRAME-RATE=50.000,AUDIO="a"\nfast.m3u8\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=2000000,RESOLUTION=1280x720,AUDIO="a"\nv.m3u8\n');
    } else if (path.endsWith('.m3u8')) {
      final last = _reads.update(path, (n) => n + 1, ifAbsent: () => 0) + 5;
      final name = path.substring(1, path.length - 5);
      response.write('#EXTM3U\n#EXT-X-TARGETDURATION:1\n#EXT-X-MEDIA-SEQUENCE:${last - 4}\n');
      if (name == 'new') response.write('#EXT-X-MAP:URI="i.mp4"\n');
      for (var i = last - 4; i <= last; i++) {
        response.write('#EXTINF:4,\n$name/$i.ts\n');
      }
    } else if (path.startsWith('/v/') || path.startsWith('/a/')) {
      final number = int.parse(path.split('/').last.split('.').first);
      // The sound's pieces lie a little differently.
      response.add(path[1] == 'v' ? _ts(0x31, 0x1b, from: number * 4.0) : _ts(0x32, 0x0f, from: number * 4.0 - 1.5));
    } else {
      response.headers.contentType = ContentType.parse(path == '/aac' ? 'audio/aac' : 'audio/mpeg');
      response.bufferOutput = false;
      final frame = path == '/aac' ? _aacFrame : _mp3Frame;
      try {
        while (!gone) {
          response.add(frame);
          await response.flush();
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
      } on Exception {
        return;
      }
    }
    await response.close();
  }
}

/// 417 bytes: 128 kbit/s at 44.1 kHz.
final _mp3Frame = [0xff, 0xfb, 0x90, 0x00, ...List.filled(413, 7)];

/// 400 bytes at 48 kHz.
final _aacFrame = [0xff, 0xf1, 0x4c, 0x80, 400 >> 3, (400 & 7) << 5 | 0x1f, 0xfc, ...List.generate(393, (i) => i & 0x7f)];

Future<void> _until(bool Function() done) async {
  for (var i = 0; i < 400 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  expect(done(), isTrue);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;
  final client = http.Client();

  group('joining picture and sound', () {
    test('goes by their times, from the first moment that has both', () {
      final joiner = TsJoiner()
        ..addVideo(_ts(0x31, 0x1b, from: 100))
        ..addAudio(_ts(0x32, 0x0f, from: 106));
      expect(joiner.take(), isEmpty);
      expect(joiner.wantsVideo, isTrue);
      joiner
        ..addVideo(_ts(0x31, 0x1b, from: 104))
        ..addVideo(_ts(0x31, 0x1b, from: 108));
      final out = joiner.take();
      final program = TsProgram.of(out)!;
      expect((program.video, program.videoType, program.audio, program.audioType, program.clock), (0x100, 0x1b, 0x101, 0x0f, 0x100));
      final packets = _read(out);
      expect(packets.first, (0x100, 108));
      expect(packets.where((p) => p.$1 == 0x101).first.$2, 108);
      expect(packets.map((p) => p.$2), [...packets.map((p) => p.$2)]..sort());
    });

    test('goes on when the clock starts over', () {
      const end = (1 << 33) / 90000;
      final joiner = TsJoiner()
        ..addVideo(_ts(0x31, 0x1b, from: end - 2))
        ..addAudio(_ts(0x32, 0x0f, from: end - 2));
      final packets = _read(joiner.take());
      expect(packets.where((p) => p.$1 == 0x100).length, greaterThan(6));
      expect(packets.last.$2, lessThan(3));
    });

    test('goes on when the station sets its clock anew', () {
      final joiner = TsJoiner();
      var got = 0;
      for (final from in [1000.0, 1004.0, 5.0, 9.0, 13.0, 17.0]) {
        joiner
          ..addVideo(_ts(0x31, 0x1b, from: from))
          ..addAudio(_ts(0x32, 0x0f, from: from));
        got = _read(joiner.take()).length;
      }
      expect(got, greaterThan(12));
    });
  });

  test('sound is taken out of a transport stream, and packed into one', () {
    final out = SoundToTs().add([1, 2, 3, ..._aacFrame, ..._aacFrame, ..._aacFrame, 0xff]);
    expect(out.length % 188, 0);
    final program = TsProgram.of(out)!;
    expect((program.audioType, program.videoType, program.clock), (TsProgram.aac, TsProgram.h264, program.video));
    expect(TsSound().add(out), [..._aacFrame, ..._aacFrame, ..._aacFrame]);

    // Joined in the middle of a frame, with something in it that looks like a start.
    final mp3 = SoundToTs();
    final joined = [..._mp3Frame.skip(300), 0xff, 0xfb, 0x90, 0, 5, ..._mp3Frame, ..._mp3Frame, ..._mp3Frame];
    final packed = [for (var i = 0; i < joined.length; i += 100) ...mp3.add(joined.skip(i).take(100).toList())];
    expect(TsProgram.of(Uint8List.fromList(packed))!.audioType, 0x03);
    expect(TsSound().add(Uint8List.fromList(packed)), [..._mp3Frame, ..._mp3Frame, ..._mp3Frame]);
  });

  test('a picture that claims level 4.2 is passed on as 4.1', () {
    List<int> piece(int level) => [
      ..._ts(0x31, 0x1b, from: 1, seconds: 0.5),
      ..._packet(0x31, [0, 0, 1, 0xe0, 0, 0, 0x80, 0, 0, 0, 0, 1, 0x09, 0xf0, 0, 0, 1, 0x67, 0x64, 0, level, 0xac], start: true),
    ];
    final bytes = Uint8List.fromList(piece(42));
    lowerLevel(bytes);
    expect(bytes, piece(41));
  });

  group('a DLNA TV', () {
    late FakeDlna tv;
    late _Web web;
    late LivePlayer player;
    late DlnaDevice device;
    final native = <(String, Object?)>[];

    setUp(() async {
      tv = await FakeDlna.start();
      web = await _Web.start();
      // Each a TV of its own, as the app remembers what one takes.
      device = DlnaDevice.parse(FakeDlna.description.replaceFirst('uuid:1', 'uuid:${tv.location.port}'), tv.location)!;
      player = LivePlayer(null, client: client)..describe = (s) => ('A & <B>', '', '');
      native.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('app.bathmubashir/window'), (call) async {
            native.add((call.method, call.arguments));
            return null;
          });
    });
    tearDown(() async {
      await player.stop();
      await player.disconnectTv();
      await tv.close();
      await web.close();
    });

    Future<void> connect({Duration patience = const Duration(seconds: 3)}) async => expect(
      await player.connectTv(device, through: DlnaSession(device, pace: const Duration(milliseconds: 30), patience: patience)),
      isTrue,
    );

    test('is listed by the name it gives itself', () async {
      final finder = DlnaFinder();
      final answer = 'HTTP/1.1 200 OK\r\nLocation: ${tv.location}\r\nST: x\r\n\r\n';
      await Future.wait([finder.hear(answer), finder.hear(answer), finder.hear('nonsense')]);
      final found = finder.devices.single;
      expect((found.name, found.model, found.host), ('[TV] Hall & Co', 'LG 42LB650V', FakeDlna.address));
      expect(found.player.control, tv.location.resolve('/av'));
      expect(DlnaDevice.parse(FakeDlna.description.replaceAll('MediaRenderer', 'MediaServer'), tv.location), isNull);
    });

    test('gets a channel whose sound is apart as one stream', () async {
      await connect();
      expect(player.tv!.volume, 0.3);
      await player.play(_station(Kind.tv, '${web.at}/apart.m3u8'));
      expect(player.status, PlayStatus.playing);
      expect(tv.metadata, contains('<dc:title>A &amp; &lt;B&gt;</dc:title>'));
      expect(tv.metadata, contains('protocolInfo="http-get:*:video/mp2t:DLNA.ORG_OP=00;'));
      expect(tv.metadata, contains(tv.uri));
      expect(Uri.parse(tv.uri!).host, '127.0.0.1');
      expect(tv.headers!.value('content-type'), 'video/mp2t');
      expect(tv.headers!.value('contentfeatures.dlna.org'), startsWith('DLNA.ORG_OP=00'));
      expect((tv.headers!.value('transfer-encoding'), tv.headers!.value('content-length')), (null, null));
      // More than the playlist held at first, so it is being read on.
      await _until(() => tv.received.length > 188 * 90);
      final packets = _read(tv.received.toBytes());
      expect(packets.map((p) => p.$1).toSet(), {0x100, 0x101});
      final pictures = [for (final (pid, time) in packets) if (pid == 0x100) time];
      expect(pictures, [for (var i = 0; i < pictures.length; i++) pictures.first + i / 2]);
      expect(native, contains(('keepWifi', true)));
    });

    test('gets radio as a channel with a black picture, over a new connection for the next station', () async {
      await connect();
      await player.play(_station(Kind.radio, '${web.at}/mp3'));
      expect(player.status, PlayStatus.playing);
      expect(tv.metadata, contains('object.item.videoItem'));
      expect(TsProgram.of(tv.received.toBytes())!.audioType, 0x03);
      final before = tv.uri;
      await player.play(_station(Kind.radio, '${web.at}/other'));
      expect((player.status, tv.uri == before), (PlayStatus.playing, false));
      final late = await client.get(Uri.parse(before!));
      expect(late.statusCode, 404);
    });

    test('that has only sound gets radio as it is, from the start of a frame', () async {
      tv.sink = 'http-get:*:audio/mpeg:*';
      await connect();
      await player.play(_station(Kind.radio, '${web.at}/mp3'));
      expect(player.status, PlayStatus.playing);
      expect(tv.metadata, contains('object.item.audioItem.musicTrack'));
      expect(tv.received.toBytes().take(417), _mp3Frame);
    });

    test('gets AAC wrapped as video when it knows no AAC', () async {
      await connect();
      await player.play(_station(Kind.radio, '${web.at}/aac'));
      expect(player.status, PlayStatus.playing);
      expect(tv.headers!.value('content-type'), 'video/mp2t');
      expect(TsProgram.of(tv.received.toBytes())!.audioType, TsProgram.aac);
    });

    test('is offered another type when it refuses one, and that one first from then on', () async {
      tv.refuses = {'video/mp2t'};
      await connect();
      await player.play(_station(Kind.tv, '${web.at}/v.m3u8'));
      expect(player.status, PlayStatus.playing);
      expect(tv.headers!.value('content-type'), 'video/mpeg');
      tv.asked.clear();
      await player.play(_station(Kind.tv, '${web.at}/v.m3u8?2'));
      expect(tv.asked.where((a) => a == 'Set'), hasLength(1));
    });

    test('that behaves like LG is won over all the same, and what it did is on record', () async {
      tv
        ..stubborn = true
        ..refuses = {'video/mp2t'};
      await connect();
      await player.play(_station(Kind.tv, '${web.at}/v.m3u8'));
      expect(player.status, PlayStatus.playing);
      expect(tv.headers!.value('content-type'), 'video/mpeg');
      expect(player.tv!.report, allOf(contains('LG 42LB650V'), contains('The TV left the stream'), contains('plays')));
    });

    test('gets a playlist or a length if that is what it wants', () async {
      tv
        ..stubborn = true
        ..wantsPieces = true;
      await connect();
      await player.play(_station(Kind.tv, '${web.at}/apart.m3u8'));
      expect(player.status, PlayStatus.playing);
      final packets = _read(tv.received.toBytes());
      expect(packets.map((p) => p.$1).toSet(), {0x100, 0x101});
      expect(packets.first.$1, 0x100);
      await player.stop();
      await player.disconnectTv();
      device = DlnaDevice.parse(FakeDlna.description.replaceFirst('uuid:1', 'uuid:2'), tv.location)!;
      tv
        ..wantsPieces = false
        ..wantsLength = true;
      await connect();
      await player.play(_station(Kind.radio, '${web.at}/mp3'));
      expect(player.status, PlayStatus.playing);
    });

    test('may take its time to answer', () async {
      tv.slowToAnswer = true;
      await connect();
      await player.play(_station(Kind.radio, '${web.at}/mp3'));
      expect(player.status, PlayStatus.playing);
    });

    test('follows the phone and its own remote control', () async {
      await connect();
      await player.play(_station(Kind.radio, '${web.at}/mp3'));
      player.setTvVolume(0.55);
      await _until(() => tv.volume == 55);
      tv.volume = 20;
      await _until(() => player.tv!.volume == 0.2);
      await player.pause();
      await _until(() => tv.state == 'STOPPED');
      expect(player.status, PlayStatus.paused);
      expect(native.last, ('keepWifi', false));
      await player.resume();
      expect(player.status, PlayStatus.playing);
      tv.stopByRemote();
      await _until(() => player.status == PlayStatus.paused);
    });

    test('is reported when it is gone', () async {
      await connect();
      await player.play(_station(Kind.radio, '${web.at}/mp3'));
      String? lost;
      player.onTvLost = (name) => lost = name;
      await tv.close();
      await _until(() => lost != null);
      expect((player.tv, player.status), (null, PlayStatus.paused));
      expect(
        await player.connectTv(device, through: DlnaSession(device)),
        isFalse,
      );
    });

    test('is not bothered with what can\'t be passed on', () async {
      await connect();
      await player.play(_station(Kind.tv, '${web.at}/new.m3u8'));
      expect(player.status, PlayStatus.failed);
      expect(tv.asked, isNot(contains('Set')));
      web.gone = true;
      await expectLater(LiveSource.of(_station(Kind.tv, ''), '${web.at}/v.m3u8', client), throwsException);
    });
  });
}
