import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/station.dart';
import 'ts.dart';

/// How a stream reaches the TV.
enum Packing { transportStream, aac, mp3, other }

/// A station's stream as one endless download, for TVs that know nothing of HLS or https.
abstract class LiveSource {
  Packing get packing;

  /// The type the station itself gives, for [Packing.other].
  String get contentType => '';

  /// Joins the stream where it is now. Ends or fails when the station does.
  Stream<List<int>> join();

  /// Looks at the start of the stream. Throws if it can't be reached or passed on.
  static Future<LiveSource> of(Station station, String url, http.Client client) async {
    final web = _Web(client, station.headers);
    final uri = Uri.parse(url);
    final response = await web.get(uri);
    final type = (response.headers['content-type'] ?? '').split(';').first.trim().toLowerCase();
    final start = BytesBuilder();
    final playlist = type.contains('mpegurl') || type.startsWith('text/') || uri.path.contains('.m3u8');
    await for (final chunk in response.stream.timeout(_Web.patience)) {
      start.add(chunk);
      if (start.length > (playlist ? 2 << 20 : 4096)) break;
    }
    final bytes = start.takeBytes();
    if (bytes.isEmpty) throw http.ClientException('Nothing there', uri);
    final text = utf8.decode(bytes, allowMalformed: true);
    if (text.trimLeft().startsWith('#EXTM3U')) return _HlsSource._open(web, _finalUri(response, uri), text);
    if (playlist) throw http.ClientException('Not a stream: $type', uri);
    return _PlainSource(web, uri, _packing(bytes) ?? Packing.other, type);
  }

  static Packing? _packing(Uint8List bytes) {
    final at = _afterTag(bytes);
    if (TsProgram.of(bytes) != null) return Packing.transportStream;
    for (var i = at; i + 1 < bytes.length; i++) {
      if (bytes[i] != 0xff) continue;
      if (bytes[i + 1] & 0xf6 == 0xf0) return Packing.aac;
      if (bytes[i + 1] & 0xe0 == 0xe0 && bytes[i + 1] & 0x06 != 0) return Packing.mp3;
    }
    return null;
  }

  /// Skips an ID3 tag, with which HLS starts each piece of plain sound.
  static int _afterTag(Uint8List b) {
    if (b.length < 10 || b[0] != 0x49 || b[1] != 0x44 || b[2] != 0x33) return 0;
    return min(b.length, 10 + (b[6] << 21 | b[7] << 14 | b[8] << 7 | b[9]));
  }
}

Uri _finalUri(http.BaseResponse response, Uri asked) => switch (response) {
  http.BaseResponseWithUrl(:final url) => url,
  _ => asked,
};

class _Web {
  _Web(this.client, this.headers);

  static const patience = Duration(seconds: 15);

  final http.Client client;
  final Map<String, String> headers;

  Future<http.StreamedResponse> get(Uri uri) async {
    final response = await client.send(http.Request('GET', uri)..headers.addAll(headers)).timeout(patience);
    if (response.statusCode >= 400) {
      unawaited(response.stream.listen(null, onError: (_) {}).cancel());
      throw http.ClientException('Status ${response.statusCode}', uri);
    }
    return response;
  }

  Future<(Uint8List, Uri)> whole(Uri uri) async {
    final response = await get(uri);
    final bytes = BytesBuilder(copy: false);
    await response.stream.timeout(patience).forEach(bytes.add);
    return (bytes.takeBytes(), _finalUri(response, uri));
  }
}

/// A stream that is one download already.
class _PlainSource extends LiveSource {
  _PlainSource(this._web, this._uri, this.packing, this.contentType);

  final _Web _web;
  final Uri _uri;
  @override
  final Packing packing;
  @override
  final String contentType;

  @override
  Stream<List<int>> join() async* {
    for (var failures = 0; ; failures++) {
      final since = Stopwatch()..start();
      try {
        final response = await _web.get(_uri);
        yield* response.stream.timeout(_Web.patience);
        debugPrint('Relay: the station ended the stream');
      } on Exception catch (e) {
        debugPrint('Relay: $e');
        if (failures >= 3) rethrow;
      }
      if (since.elapsed > const Duration(seconds: 30)) failures = 0;
      if (failures >= 3) throw http.ClientException('The station is gone', _uri);
      await Future<void>.delayed(Duration(seconds: 1 << failures));
    }
  }
}

class _Piece {
  const _Piece(this.uri, this.number, this.seconds);
  final Uri uri;
  final int number;
  final double seconds;
}

class _Playlist {
  _Playlist(this.pieces, this.target, {required this.ended});

  final List<_Piece> pieces;
  final double target;
  final bool ended;

  static _Playlist parse(String text, Uri uri) {
    final pieces = <_Piece>[];
    var number = 0, seconds = 0.0, target = 6.0, ended = false;
    for (final line in const LineSplitter().convert(text).map((l) => l.trim())) {
      final value = line.substring(line.indexOf(':') + 1);
      if (line.startsWith('#EXTINF:')) {
        seconds = double.tryParse(value.split(',').first) ?? 0;
      } else if (line.startsWith('#EXT-X-MEDIA-SEQUENCE:')) {
        number = int.tryParse(value) ?? 0;
      } else if (line.startsWith('#EXT-X-TARGETDURATION:')) {
        target = double.tryParse(value) ?? target;
      } else if (line == '#EXT-X-ENDLIST') {
        ended = true;
      } else if (line.startsWith('#EXT-X-MAP') ||
          line.startsWith('#EXT-X-BYTERANGE') ||
          (line.startsWith('#EXT-X-KEY') && !line.contains('METHOD=NONE'))) {
        throw FormatException('Can\'t be passed on: $line');
      } else if (line.isNotEmpty && !line.startsWith('#')) {
        pieces.add(_Piece(uri.resolve(line), number++, seconds));
      }
    }
    if (pieces.isEmpty) throw const FormatException('An empty playlist');
    return _Playlist(pieces, max(1, target), ended: ended);
  }
}

class _Variant {
  const _Variant(this.uri, this.bandwidth, this.sound, {this.easy = true});
  final Uri uri;
  final int bandwidth;

  /// Within what full HD TVs from around 2014 are specified for: H.264 up to level 4.1, 30 pictures a
  /// second at full height.
  final bool easy;

  /// The playlist of the sound, where it is apart from the picture.
  final Uri? sound;
}

/// Fetches an HLS stream piece by piece, as a player does, and strings the pieces together.
class _HlsSource extends LiveSource {
  _HlsSource._(this._web, this._variants, this.packing, {required this.onlySound});

  final _Web _web;

  /// From the best to the lightest; the first is in use.
  final List<_Variant> _variants;
  @override
  final Packing packing;

  /// The pieces are transport streams that carry nothing but sound.
  final bool onlySound;

  /// More than this is a burden for the phone's Wi-Fi, which carries everything twice.
  static const _enough = 6000000;

  static Future<LiveSource> _open(_Web web, Uri uri, String text) async {
    var variants = _parse(text, uri);
    if (variants.isEmpty) {
      variants = [_Variant(uri, 0, null)];
    } else {
      variants.sort((a, b) => b.bandwidth - a.bandwidth);
      final fit = variants.where((v) => v.bandwidth <= _enough).toList();
      variants = fit.isEmpty ? [variants.last] : fit;
    }
    while (true) {
      final playlist = await _read(web, variants.first.uri);
      if (variants.first.sound case final sound?) await _read(web, sound);
      final piece = playlist.pieces.last;
      final spent = Stopwatch()..start();
      final (bytes, _) = await web.whole(piece.uri);
      // A connection that can't keep up is better noticed now than when the TV has run dry.
      if (variants.length > 1 && piece.seconds > 0 && spent.elapsedMilliseconds > piece.seconds * 700) {
        variants.removeAt(0);
        continue;
      }
      final program = TsProgram.of(bytes);
      final packing = LiveSource._packing(bytes);
      if (packing == null) throw const FormatException('An unknown packing');
      final onlySound = program != null && program.video == null && variants.first.sound == null;
      return _HlsSource._(web, variants, switch (program?.audioType) {
        TsProgram.aac when onlySound => Packing.aac,
        final type when onlySound && TsProgram.mpegAudio.contains(type) => Packing.mp3,
        _ => packing,
      }, onlySound: onlySound);
    }
  }

  static List<_Variant> _parse(String text, Uri uri) {
    final lines = const LineSplitter().convert(text).map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    Map<String, String> attributes(String line) => {
      for (final m in RegExp(r'([A-Z0-9-]+)=("[^"]*"|[^,]*)').allMatches(line)) m[1]!: m[2]!.replaceAll('"', ''),
    };
    final sounds = <String, Uri>{};
    for (final line in lines.where((l) => l.startsWith('#EXT-X-MEDIA:'))) {
      final a = attributes(line);
      final group = a['GROUP-ID'], link = a['URI'];
      if (a['TYPE'] != 'AUDIO' || group == null || link == null) continue;
      if (a['DEFAULT'] == 'YES' || !sounds.containsKey(group)) sounds[group] = uri.resolve(link);
    }
    final variants = <_Variant>[];
    for (final (i, line) in lines.indexed) {
      if (!line.startsWith('#EXT-X-STREAM-INF:')) continue;
      final link = lines.skip(i + 1).where((l) => !l.startsWith('#')).firstOrNull;
      if (link == null) continue;
      final a = attributes(line);
      final height = int.tryParse((a['RESOLUTION'] ?? '').split('x').last) ?? 0;
      final codecs = a['CODECS'] ?? '';
      // Older TVs know neither HEVC nor more than full HD.
      if (height > 1088 || codecs.contains('hvc1') || codecs.contains('hev1')) continue;
      final address = uri.resolve(link), sound = sounds[a['AUDIO']];
      final level = int.tryParse(RegExp(r'avc1\.[0-9a-fA-F]{4}([0-9a-fA-F]{2})').firstMatch(codecs)?[1] ?? '', radix: 16) ?? 0;
      final rate = double.tryParse(a['FRAME-RATE'] ?? '') ?? 0;
      variants.add(
        _Variant(
          address,
          int.tryParse(a['BANDWIDTH'] ?? '') ?? 0,
          sound == address ? null : sound,
          easy: level <= 41 && (height <= 720 || rate <= 30),
        ),
      );
    }
    if (variants.any((v) => v.easy)) variants.removeWhere((v) => !v.easy);
    if (variants.isEmpty && text.contains('#EXT-X-STREAM-INF')) throw const FormatException('Only formats too new for the TV');
    // Versions with sound alone are for poor connections.
    final withPicture = lines.where((l) => l.contains('RESOLUTION=')).isNotEmpty;
    if (withPicture && variants.length > 1) {
      final heard = {
        for (final (i, line) in lines.indexed)
          if (line.startsWith('#EXT-X-STREAM-INF:') && !line.contains('RESOLUTION='))
            uri.resolve(lines.skip(i + 1).firstWhere((l) => !l.startsWith('#'), orElse: () => '')),
      };
      final seen = variants.where((v) => !heard.contains(v.uri)).toList();
      if (seen.isNotEmpty) return seen;
    }
    return variants;
  }

  static Future<_Playlist> _read(_Web web, Uri uri) async {
    final (bytes, at) = await web.whole(uri);
    return _Playlist.parse(utf8.decode(bytes, allowMalformed: true), at);
  }

  @override
  Stream<List<int>> join() async* {
    final sound = _variants.first.sound;
    if (sound != null) {
      yield* _joined(sound);
    } else if (onlySound) {
      final taker = TsSound();
      yield* _pieces(() => _variants.first.uri, lighten: true).map(taker.add);
    } else {
      yield* _pieces(() => _variants.first.uri, lighten: true).map((b) => Uint8List.sublistView(b, LiveSource._afterTag(b)));
    }
  }

  Stream<List<int>> _joined(Uri sound) async* {
    final joiner = TsJoiner();
    final pictures = StreamIterator(_pieces(() => _variants.first.uri, lighten: true));
    final sounds = StreamIterator(_pieces(() => sound));
    try {
      // Both at once, so that they start at about the same moment.
      final started = await Future.wait([pictures.moveNext(), sounds.moveNext()]);
      if (started.contains(false)) return;
      joiner
        ..addVideo(pictures.current)
        ..addAudio(sounds.current);
      while (true) {
        final ready = joiner.take();
        if (ready.isNotEmpty) yield ready;
        if (joiner.wantsVideo) {
          if (!await pictures.moveNext()) return;
          joiner.addVideo(pictures.current);
        } else {
          if (!await sounds.moveNext()) return;
          joiner.addAudio(sounds.current);
        }
      }
    } finally {
      await pictures.cancel();
      await sounds.cancel();
    }
  }

  /// The pieces of one playlist, from just before the live end onwards.
  Stream<Uint8List> _pieces(Uri Function() address, {bool lighten = false}) async* {
    var uri = address();
    var playlist = await _read(_web, uri);
    int atEnd(_Playlist p) => p.ended ? p.pieces.first.number : p.pieces[max(0, p.pieces.length - 3)].number;
    var next = atEnd(playlist);
    var failures = 0, slow = 0;
    final waiting = Stopwatch()..start();
    while (true) {
      for (final piece in playlist.pieces) {
        if (piece.number < next) continue;
        final spent = Stopwatch()..start();
        Uint8List? bytes;
        try {
          bytes = (await _web.whole(piece.uri)).$1;
          failures = 0;
        } on Exception catch (e) {
          debugPrint('Relay: $e');
          // The next playlist has a fresh address, or a later piece.
          if (++failures > 5) rethrow;
          if (failures.isEven) next = piece.number + 1;
          break;
        }
        next = piece.number + 1;
        lowerLevel(bytes);
        slow = spent.elapsedMilliseconds > piece.seconds * 1000 ? slow + 1 : 0;
        yield bytes;
        waiting.reset();
        if (lighten && slow >= 3 && _variants.length > 1) {
          _variants.removeAt(0);
          slow = 0;
        }
        if (uri != address()) break;
      }
      if (playlist.ended && next > playlist.pieces.last.number) return;
      if (waiting.elapsed.inSeconds > max(30, playlist.target * 4)) throw http.ClientException('The station is gone', uri);
      if (next > playlist.pieces.last.number || failures > 0) {
        await Future<void>.delayed(Duration(milliseconds: (playlist.target * 400).clamp(500, 4000).round()));
      }
      uri = address();
      try {
        playlist = await _read(_web, uri);
      } on Exception catch (e) {
        debugPrint('Relay: $e');
        if (++failures > 5) rethrow;
        continue;
      }
      // Fallen behind, or numbered anew by the station.
      final first = playlist.pieces.first.number, last = playlist.pieces.last.number;
      if (next < first || next > last + 5) next = atEnd(playlist);
    }
  }
}
