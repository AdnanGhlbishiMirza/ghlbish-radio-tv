import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/station.dart';

/// What the TV has to be told about a stream before it opens it.
class CastMedia {
  const CastMedia(this.url, this.contentType, {this.audioFormat, this.videoFormat});

  static const hls = 'application/x-mpegurl';

  final String url, contentType;

  /// How HLS audio and video are packed. The TV assumes MPEG-TS when not told.
  final String? audioFormat, videoFormat;

  /// Looks at the start of the stream, since neither the type nor the packing shows in its address.
  /// A stream the phone can't look at is still worth trying on the TV.
  static Future<CastMedia> of(Station station, String url, http.Client client) async {
    final looksHls = station.hls || station.kind == Kind.tv || url.toLowerCase().contains('.m3u8');
    try {
      final (type, start) = await _peek(Uri.parse(url), station.headers, client);
      final text = utf8.decode(start, allowMalformed: true);
      if (text.trimLeft().startsWith('#EXTM3U')) return await _hls(url, text, station.headers, client);
      if (type.startsWith('audio/') || type.startsWith('video/') || type == 'application/ogg') {
        return CastMedia(url, _playable[type] ?? type);
      }
    } on Exception {
      // Judged by its address below.
    }
    return CastMedia(url, looksHls ? hls : 'audio/mpeg');
  }

  static const _playable = {'audio/aacp': 'audio/aac', 'audio/mp3': 'audio/mpeg', 'application/ogg': 'audio/ogg'};

  static Future<CastMedia> _hls(String url, String playlist, Map<String, String> headers, http.Client client) async {
    final audio = RegExp('#EXT-X-MEDIA:.*TYPE=AUDIO.*URI="([^"]+)"').firstMatch(playlist)?.group(1);
    final variant = RegExp(r'#EXT-X-STREAM-INF:[^\n]*\n(?:#[^\n]*\n|\s*\n)*([^#\s]\S*)').firstMatch(playlist)?.group(1);
    try {
      Future<String> list(String? link) async => link == null
          ? playlist
          : utf8.decode((await _peek(Uri.parse(url).resolve(link), headers, client)).$2, allowMalformed: true);
      final lists = await Future.wait([list(variant), if (audio != null) list(audio)]);
      bool fmp4(String list) => list.contains('#EXT-X-MAP');
      bool aac(String list) =>
          list.split('\n').any((line) => !line.startsWith('#') && RegExp(r'\.aac(\?|\s|$)').hasMatch(line));
      return CastMedia(
        url,
        hls,
        audioFormat: fmp4(lists.last) ? 'fmp4' : (aac(lists.last) ? 'aac' : null),
        videoFormat: fmp4(lists.first) ? 'fmp4' : null,
      );
    } on Exception {
      return CastMedia(url, hls);
    }
  }

  /// The type and first bytes. A live stream never ends, so it is left after a playlist's worth.
  static Future<(String, Uint8List)> _peek(Uri uri, Map<String, String> headers, http.Client client) async {
    final response = await client.send(http.Request('GET', uri)..headers.addAll(headers)).timeout(_patience);
    final type = (response.headers['content-type'] ?? '').split(';').first.trim().toLowerCase();
    final start = BytesBuilder();
    if (response.statusCode >= 400) {
      unawaited(response.stream.listen(null).cancel());
      throw http.ClientException('Status ${response.statusCode}', uri);
    }
    await for (final chunk in response.stream.timeout(_patience)) {
      start.add(chunk);
      final playlist = type.contains('mpegurl') || type.startsWith('text/') || uri.path.contains('.m3u8');
      if (start.length > (playlist ? 512 * 1024 : 16)) break;
    }
    return (type, start.takeBytes());
  }

  static const _patience = Duration(seconds: 6);
}
