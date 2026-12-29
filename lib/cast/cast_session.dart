import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/station.dart';
import 'cast_media.dart';
import 'cast_message.dart';
import 'tv.dart';

export 'tv.dart';

/// A TV, or another Google Cast device, found on the network.
class CastDevice extends TvDevice {
  const CastDevice({required super.id, required super.name, required super.host, required this.port, super.model});

  final int port;

  @override
  TvSession session() => CastSession(this);
}

typedef CastConnector = Future<Socket> Function(String host, int port);

/// Shows streams on a Google Cast device. The device opens each stream itself; the phone only directs it.
///
/// Uses the media player that every Cast device carries, so it needs neither Google Play services nor
/// a registered app.
class CastSession extends TvSession {
  CastSession(this.device, {CastConnector? connector, this.patience = const Duration(seconds: 15)})
    : _connector = connector ?? _secure;

  static const _player = 'CC1AD845';
  static const _phone = 'sender-0', _platform = 'receiver-0';
  static const _connection = 'urn:x-cast:com.google.cast.tp.connection';
  static const _heartbeat = 'urn:x-cast:com.google.cast.tp.heartbeat';
  static const _receiver = 'urn:x-cast:com.google.cast.receiver';
  static const _media = 'urn:x-cast:com.google.cast.media';

  @override
  final CastDevice device;
  final CastConnector _connector;

  /// How long the device may stay silent.
  final Duration patience;

  Socket? _socket;
  Timer? _pulse;
  final _silence = Stopwatch();
  int _requests = 0;
  final _answers = <int, Completer<Map<String, dynamic>>>{};

  /// The running player on the device, and where to write to it.
  String? _appSession, _transport;
  int? _mediaSession;
  Completer<void>? _started;
  int? _loadRequest;
  bool _closed = false;
  bool _rejoining = false;

  /// Cast devices sign their own certificates, so there is no authority to check them against.
  static Future<Socket> _secure(String host, int port) =>
      SecureSocket.connect(host, port, onBadCertificate: (_) => true, timeout: const Duration(seconds: 8));

  @override
  Future<void> connect() async {
    try {
      await _open();
      _useApp(await _ask(_receiver, {'type': 'LAUNCH', 'appId': _player}));
      if (_transport == null) throw const CastException('The player did not start');
    } catch (_) {
      final socket = _socket;
      _shut();
      socket?.destroy();
      rethrow;
    }
  }

  Future<void> _open() async {
    final socket = await _connector(device.host, device.port);
    if (_closed) {
      socket.destroy();
      throw const CastException('Closed');
    }
    _socket = socket;
    final reader = CastMessageReader();
    socket.listen(
      (bytes) {
        if (socket != _socket) return;
        _silence.reset();
        try {
          reader.add(bytes).forEach(_onMessage);
        } on Object catch (e) {
          debugPrint('Cast: unreadable message: $e');
          _onLost(socket);
        }
      },
      onError: (_) => _onLost(socket),
      onDone: () => _onLost(socket),
      cancelOnError: true,
    );
    // Write errors surface here; the listener above hears of the same loss.
    unawaited(socket.done.then((_) {}, onError: (_) {}));
    _silence
      ..reset()
      ..start();
    _pulse = Timer.periodic(patience ~/ 3, (_) {
      if (_silence.elapsed > patience) {
        _onLost(socket);
      } else {
        _send(_heartbeat, _platform, {'type': 'PING'});
      }
    });
    _send(_connection, _platform, {'type': 'CONNECT'});
  }

  int _openings = 0;

  @override
  Future<void> open(Station station, String url, http.Client client, {required String title, required String subtitle}) async {
    final opening = ++_openings;
    final media = await CastMedia.of(station, url, client);
    if (opening != _openings) throw const CastException('Replaced');
    await load(media, title: title, subtitle: subtitle);
  }

  /// Opens a stream, and completes once it plays. Throws if the device can't play it.
  Future<void> load(CastMedia media, {required String title, required String subtitle}) async {
    final started = _started = Completer<void>();
    // A newer load may take over before anyone waits for this one.
    unawaited(started.future.catchError((_) {}));
    _mediaSession = null;
    final answer = await _ask(_media, {
      'type': 'LOAD',
      'autoplay': true,
      'media': {
        'contentId': media.url,
        'contentUrl': media.url,
        'contentType': media.contentType,
        'streamType': 'LIVE',
        'hlsSegmentFormat': ?media.audioFormat,
        'hlsVideoSegmentFormat': ?media.videoFormat,
        'metadata': {'metadataType': 0, 'title': title, 'subtitle': subtitle},
      },
    }, wait: patience * 2, onSent: (id) => _loadRequest = id);
    if (answer['type'] != 'MEDIA_STATUS') throw CastException('${answer['type']}');
    await started.future.timeout(patience * 2);
  }

  @override
  void pause() => _command('PAUSE');

  @override
  void stop() {
    _openings++;
    _command('STOP');
  }

  void _command(String type) {
    if (_mediaSession case final id?) _send(_media, _transport, {'type': type, 'mediaSessionId': id, 'requestId': ++_requests});
  }

  @override
  void setVolume(double level) {
    volume = level.clamp(0, 1).toDouble();
    _send(_receiver, _platform, {'type': 'SET_VOLUME', 'volume': {'level': volume}, 'requestId': ++_requests});
  }

  @override
  Future<void> close() async {
    final socket = _socket;
    if (_appSession case final id?) _send(_receiver, _platform, {'type': 'STOP', 'sessionId': id, 'requestId': ++_requests});
    _shut();
    try {
      await socket?.flush();
      await socket?.close();
    } on Object {
      // It was gone already.
    }
    socket?.destroy();
  }

  void _shut() {
    _closed = true;
    _drop();
  }

  void _drop() {
    _pulse?.cancel();
    _silence.stop();
    // Left for close() to flush; its listener no longer counts.
    final socket = _socket;
    _socket = null;
    if (!_closed) socket?.destroy();
    for (final answer in _answers.values) {
      answer.completeError(const CastException('Connection lost'));
    }
    _answers.clear();
    if (_started case final started? when !started.isCompleted) started.completeError(const CastException('Connection lost'));
  }

  /// Phones cut idle connections and change Wi-Fi access points while the TV plays on, so look for
  /// the same player before giving up.
  Future<void> _onLost(Socket socket) async {
    if (_closed || socket != _socket || _rejoining) return;
    final app = _appSession;
    _drop();
    if (app == null) return;
    _rejoining = true;
    for (final wait in const [0, 2, 5, 10]) {
      await Future<void>.delayed(Duration(seconds: wait));
      if (_closed) return;
      try {
        await _open();
        final status = await _ask(_receiver, {'type': 'GET_STATUS'});
        _rejoining = false;
        _useApp(status);
        if (_appSession == app) _send(_media, _transport, {'type': 'GET_STATUS', 'requestId': ++_requests});
        return;
      } on Object catch (e) {
        debugPrint('Cast: not back yet: $e');
        _drop();
      }
    }
    _end();
  }

  void _end() {
    if (_closed) return;
    final socket = _socket;
    _shut();
    socket?.destroy();
    onClosed?.call();
  }

  /// Takes the player out of a RECEIVER_STATUS. Another session there means that someone else took over.
  void _useApp(Map<String, dynamic> message) {
    if (message['status'] case final Map<String, dynamic> status) {
      if (status['volume'] case {'level': final num level}) {
        volume = level.toDouble();
        onVolume?.call(volume!);
      }
      final apps = (status['applications'] as List? ?? const []).cast<Map<String, dynamic>>();
      final ours = apps.where((a) => a['appId'] == _player && (_appSession == null || a['sessionId'] == _appSession)).firstOrNull;
      if (ours == null) {
        if (_appSession != null) _end();
        return;
      }
      if (_appSession != null && _transport == ours['transportId'] && _greeted == _socket) return;
      _appSession = ours['sessionId'] as String?;
      _transport = ours['transportId'] as String?;
      _greeted = _socket;
      _send(_connection, _transport, {'type': 'CONNECT'});
    }
  }

  /// The connection on which the player has been told that we are here.
  Socket? _greeted;

  Future<Map<String, dynamic>> _ask(
    String namespace,
    Map<String, dynamic> message, {
    Duration? wait,
    void Function(int id)? onSent,
  }) async {
    final id = ++_requests;
    onSent?.call(id);
    final answer = _answers[id] = Completer();
    _send(namespace, namespace == _media ? _transport : _platform, {...message, 'requestId': id});
    try {
      return await answer.future.timeout(wait ?? patience);
    } finally {
      _answers.remove(id);
    }
  }

  void _send(String namespace, String? to, Map<String, dynamic> message) {
    if (to == null) return;
    try {
      _socket?.add(CastMessage(_phone, to, namespace, jsonEncode(message)).encode());
    } on Object catch (e) {
      debugPrint('Cast: could not send: $e');
    }
  }

  void _onMessage(CastMessage message) {
    final json = message.json;
    final type = json['type'];
    if (message.namespace == _heartbeat) {
      if (type == 'PING') _send(_heartbeat, message.source, {'type': 'PONG'});
      return;
    }
    if (type == 'CLOSE' && message.namespace == _connection) {
      if (message.source == _transport || message.source == _platform) _end();
      return;
    }
    final answer = _answers[json['requestId']];
    // While the player starts, the device reports in without it; the answer is the one that has it.
    final launching = type == 'RECEIVER_STATUS' && _appSession == null;
    if (launching) {
      final apps = (json['status'] as Map?)?['applications'] as List? ?? const [];
      final ready = apps.any((a) => (a as Map)['appId'] == _player && a['transportId'] != null);
      if (!ready) return;
      // Some devices send it as news instead of as the answer.
      for (final waiting in _answers.values.where((c) => !c.isCompleted)) {
        waiting.complete(json);
      }
      return;
    }
    if (type == 'RECEIVER_STATUS') _useApp(json);
    if (answer != null && !answer.isCompleted) answer.complete(json);
    if (type == 'MEDIA_STATUS') {
      for (final status in (json['status'] as List? ?? const []).cast<Map<String, dynamic>>()) {
        _onMedia(status, isAnswer: json['requestId'] == _loadRequest);
      }
    }
  }

  void _onMedia(Map<String, dynamic> status, {required bool isAnswer}) {
    final id = status['mediaSessionId'];
    if (id is! int) return;
    // Sessions count up: a lower number is the stream before this one, saying goodbye.
    final started = _started;
    final opening = started != null && !started.isCompleted;
    if (_mediaSession == null) {
      if (!isAnswer && opening) return;
      _mediaSession = id;
    } else if (id < _mediaSession!) {
      return;
    }
    _mediaSession = id;
    final state = switch (status['playerState']) {
      'PLAYING' => CastState.playing,
      'PAUSED' => CastState.paused,
      'IDLE' when status['idleReason'] == 'ERROR' => CastState.failed,
      'IDLE' when status['idleReason'] != null => CastState.ended,
      _ => CastState.loading,
    };
    if (opening) {
      if (state == CastState.failed || state == CastState.ended) {
        started.completeError(CastException('${status['idleReason']}'));
      } else if (state != CastState.loading) {
        started.complete();
      }
    } else {
      onState?.call(state);
    }
  }
}
