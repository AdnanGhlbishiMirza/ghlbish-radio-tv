import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'live_source.dart';
import 'ts.dart';

/// How a stream is handed to the TV. TVs differ in what they take, and seldom say so.
enum Delivery {
  /// One download without a stated length, which lasts as long as the connection.
  endless,

  /// The same, but claiming to be a very long file.
  sized,

  /// A playlist of short pieces (HLS), renewed as the stream goes on.
  pieces,
}

/// Hands streams on to a TV in the same network, over plain http.
class Relay {
  HttpServer? _server;
  final _key = Random.secure().nextInt(1 << 32).toRadixString(16);
  int _count = 0;
  _Offer? _offer;

  /// Told of each request of the TV and how it ended.
  void Function(String line)? log;

  /// Whether the TV has come for the current stream.
  bool get fetched => _offer?.fetched ?? false;

  /// How much of it the TV has taken, in bytes.
  int get sent => _offer?.sent ?? 0;

  /// How long the TV has had no connection open. Null while it has one, or if it never came.
  Duration? get idle => switch (_offer) {
    final offer? when offer.fetched && offer.open == 0 => offer.left.elapsed,
    _ => null,
  };

  /// The station went away while the TV was watching.
  bool get lost => _offer?.lost ?? false;

  Future<void> start() async {
    final server = _server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    server.listen((request) => unawaited(_answer(request).catchError((Object e) => debugPrint('Relay: $e'))));
  }

  /// Replaces what was offered before. Returns the address, for a TV that reaches the phone at [host].
  /// [asVideo] gives plain sound a black picture. [features] is what the answers say in the DLNA header, if anything.
  String offer(
    LiveSource source, {
    required String host,
    required String contentType,
    String? features,
    bool asVideo = false,
    Delivery delivery = Delivery.endless,
  }) {
    withdraw();
    final ending = switch (contentType) {
      _ when delivery == Delivery.pieces => 'm3u8',
      'audio/mpeg' => 'mp3',
      final type when type.startsWith('audio/') => 'aac',
      _ => 'ts',
    };
    final offer = _offer = _Offer(source, '/$_key/${++_count}', ending, contentType, features, asVideo, delivery);
    return 'http://$host:${_server!.port}${offer.path}.$ending';
  }

  void withdraw() {
    _offer?.pieces?.close();
    _offer = null;
  }

  Future<void> close() async {
    withdraw();
    await _server?.close(force: true);
  }

  Future<void> _answer(HttpRequest request) async {
    final response = request.response, path = request.uri.path;
    final offer = _offer;
    final piece = offer?.pieceAt(path);
    if (offer == null ||
        (path != '${offer.path}.${offer.ending}' && piece == null) ||
        !const {'GET', 'HEAD'}.contains(request.method)) {
      log?.call('${request.method} for something else');
      response.statusCode = HttpStatus.notFound;
      return response.close();
    }
    final range = request.headers.value('range');
    final before = offer.sent;
    log?.call('TV asks: ${request.method}');
    offer
      ..open += 1
      ..fetched = offer.fetched || request.method == 'GET';
    try {
      final headers = response.headers;
      headers.persistentConnection = false;
      void add(String name, String value) => headers.add(name, value, preserveHeaderCase: true);
      add('Content-Type', piece == null ? offer.contentType : 'video/mp2t');
      add('Cache-Control', 'no-cache');
      if (offer.features case final features?) {
        add('transferMode.dlna.org', request.headers.value('transferMode.dlna.org') ?? 'Streaming');
        add('contentFeatures.dlna.org', features);
      }
      if (offer.delivery == Delivery.pieces) {
        await _answerPiece(offer, request, piece);
      } else {
        await _answerStream(offer, request, range);
      }
    } finally {
      offer.open--;
      offer.left.reset();
      log?.call([
        request.method,
        if (piece != null) 'piece',
        if (range != null) '[$range]',
        '${response.statusCode}',
        '${(offer.sent - before) ~/ 1024} KB',
        request.headers.value('user-agent') ?? '',
      ].join(' '));
    }
  }

  Future<void> _answerPiece(_Offer offer, HttpRequest request, String? piece) async {
    final response = request.response;
    final pieces = offer.pieces ??= _Pieces(offer.stream(this), offer.path.split('/').last);
    final body = piece == null ? await pieces.playlist() : pieces.held[piece];
    if (body == null) {
      response.statusCode = HttpStatus.notFound;
      if (pieces.failed) offer.lost = true;
      return response.close();
    }
    response.contentLength = body.length;
    if (request.method == 'GET') {
      response.add(body);
      if (piece != null) offer.sent += body.length;
    }
    await response.close();
  }

  static const _long = 1 << 36;

  Future<void> _answerStream(_Offer offer, HttpRequest request, String? range) async {
    final response = request.response;
    if (offer.delivery == Delivery.sized) {
      response.contentLength = _long;
      if (range != null) {
        // What has not been broadcast yet can't be had, so any place asked for is the present.
        final from = min(_long - 1, int.tryParse(RegExp(r'bytes=(\d+)').firstMatch(range)?[1] ?? '') ?? 0);
        response
          ..statusCode = HttpStatus.partialContent
          ..contentLength = _long - from;
        response.headers.add('Content-Range', 'bytes $from-${_long - 1}/$_long', preserveHeaderCase: true);
      }
      response.headers.add('Accept-Ranges', 'bytes', preserveHeaderCase: true);
    } else {
      // Without a length and unchunked, the stream lasts as long as the connection.
      response.contentLength = -1;
      response.headers
        ..chunkedTransferEncoding = false
        ..add('Accept-Ranges', 'none', preserveHeaderCase: true);
    }
    if (request.method == 'HEAD') {
      return response.close().then<void>((_) {}, onError: (_) {});
    }
    response.bufferOutput = false;
    var failed = false;
    await response.addStream(
      offer.stream(this).map((bytes) {
        offer.sent += bytes.length;
        return bytes;
      }).handleError((Object e) {
        debugPrint('Relay: $e');
        failed = true;
      }),
    );
    if (failed) offer.lost = true;
    // Shorter than claimed, which only means that it is over.
    await response.close().then<void>((_) {}, onError: (_) {});
  }

  /// [stream], but once left it keeps to itself what still goes wrong with a request under way.
  static Stream<List<int>> _leavable(Stream<List<int>> stream) {
    late final StreamSubscription<List<int>> heard;
    late final StreamController<List<int>> out;
    out = StreamController(
      onListen: () => heard = stream.listen(out.add, onError: out.addError, onDone: out.close),
      onPause: () => heard.pause(),
      onResume: () => heard.resume(),
      onCancel: () => unawaited(heard.cancel().catchError((Object _) {})),
    );
    return out.stream;
  }
}

class _Offer {
  _Offer(this.source, this.path, this.ending, this.contentType, this.features, this.asVideo, this.delivery);

  final LiveSource source;
  final String path, ending, contentType;
  final String? features;
  final bool asVideo;
  final Delivery delivery;
  _Pieces? pieces;
  bool fetched = false, lost = false;
  int sent = 0, open = 0;
  final left = Stopwatch()..start();

  /// The name of the piece that [asked] is for.
  String? pieceAt(String asked) =>
      delivery == Delivery.pieces && asked.startsWith('$path-') ? asked.split('/').last : null;

  Stream<List<int>> stream(Relay relay) {
    final packer = asVideo ? SoundToTs() : null;
    final sound = !asVideo && const {Packing.aac, Packing.mp3}.contains(source.packing) ? SoundCutter() : null;
    return Relay._leavable(source.join())
        .takeWhile((_) => relay._offer == this)
        .map((bytes) => packer?.add(bytes) ?? sound?.add(bytes).expand((f) => f.bytes).toList() ?? bytes);
  }
}

/// The latest pieces of a stream, and the playlist that names them.
class _Pieces {
  _Pieces(Stream<List<int>> stream, this._name) {
    final cutter = TsCutter();
    _reading = stream.listen(
      (bytes) => cutter.add(bytes).forEach(_keep),
      onError: (Object e) {
        debugPrint('Relay: $e');
        _end();
      },
      onDone: _end,
    );
  }

  final String _name;
  late final StreamSubscription<List<int>> _reading;
  final held = <String, Uint8List>{};
  final _lengths = <double>[];
  int _count = 0;
  bool failed = false;
  final _ready = Completer<void>();

  static const _enough = 3, _most = 12;

  void _keep((Uint8List, double) piece) {
    held['$_name-${_count++}.ts'] = piece.$1;
    _lengths.add(piece.$2);
    if (held.length > _most) {
      held.remove(held.keys.first);
      _lengths.removeAt(0);
    }
    if (held.length >= _enough && !_ready.isCompleted) _ready.complete();
  }

  void _end() {
    failed = true;
    if (!_ready.isCompleted) _ready.complete();
  }

  /// Null when the station is gone.
  Future<Uint8List?> playlist() async {
    await _ready.future.timeout(const Duration(seconds: 25), onTimeout: () {});
    if (failed || held.isEmpty) return null;
    // The oldest are still held for a TV that is late, but no longer named.
    final from = max(0, held.length - 6);
    return Uint8List.fromList(
      [
        '#EXTM3U',
        '#EXT-X-VERSION:3',
        '#EXT-X-TARGETDURATION:${_lengths.reduce(max).ceil()}',
        '#EXT-X-MEDIA-SEQUENCE:${_count - held.length + from}',
        for (final (i, name) in held.keys.indexed.skip(from)) ...['#EXTINF:${_lengths[i].toStringAsFixed(3)},', name],
        '',
      ].join('\n').codeUnits,
    );
  }

  void close() {
    unawaited(_reading.cancel());
    _end();
  }
}
