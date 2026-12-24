import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:live_player/cast/cast_message.dart';

/// Answers like a TV with Google Cast. Links containing "broken" do not play there.
class FakeTv {
  FakeTv(Stream<Socket> phones, {this.port = 0}) {
    _listening = phones.listen(_serve, onError: (_) {});
  }

  static Future<FakeTv> start() async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    return FakeTv(server, port: server.port);
  }

  final int port;
  late final StreamSubscription<Socket> _listening;
  final _phones = <Socket>[];

  /// The media the phone asked for, in order.
  final loaded = <Map<String, dynamic>>[];

  /// Everything else it asked for.
  final asked = <String>[];
  double volume = 0.4;
  int connections = 0;
  bool running = false;
  bool silent = false;
  int _media = 0;
  String _state = 'IDLE';
  String? _idleReason;

  Future<void> close() async {
    dropConnections();
    await _listening.cancel();
  }

  void dropConnections() {
    for (final phone in _phones) {
      phone.destroy();
    }
    _phones.clear();
  }

  /// Someone uses the TV's own remote control.
  void change(String state, {String? idleReason}) {
    _state = state;
    _idleReason = idleReason;
    _tellMedia(0);
  }

  /// Another phone starts another app.
  void takeOver() {
    running = false;
    _tellReceiver(0);
  }

  void _serve(Socket phone) {
    connections++;
    _phones.add(phone);
    unawaited(phone.done.then((_) {}, onError: (_) {}));
    final reader = CastMessageReader();
    phone.listen((bytes) {
      if (!silent) reader.add(bytes).forEach((m) => _onMessage(phone, m));
    }, onError: (_) {}, onDone: phone.destroy);
  }

  void _send(String namespace, String from, Map<String, dynamic> message) {
    for (final phone in _phones) {
      phone.add(CastMessage(from, '*', 'urn:x-cast:com.google.cast.$namespace', jsonEncode(message)).encode());
    }
  }

  void _tellReceiver(int request) => _send('receiver', 'receiver-0', {
    'type': 'RECEIVER_STATUS',
    'requestId': request,
    'status': {
      'volume': {'level': volume, 'muted': false},
      if (running) 'applications': [{'appId': 'CC1AD845', 'sessionId': 'app-1', 'transportId': 'web-1'}],
    },
  });

  void _tellMedia(int request) => _send('media', 'web-1', {
    'type': 'MEDIA_STATUS',
    'requestId': request,
    'status': [{'mediaSessionId': _media, 'playerState': _state, 'idleReason': ?_idleReason}],
  });

  void _onMessage(Socket phone, CastMessage message) {
    final json = message.json;
    final request = json['requestId'] as int? ?? 0;
    switch (json['type']) {
      case 'PING':
        _send('tp.heartbeat', 'receiver-0', {'type': 'PONG'});
      case 'CONNECT':
        break;
      case 'LAUNCH':
        // First the news that nothing runs yet, then the player.
        _tellReceiver(0);
        running = true;
        _tellReceiver(request);
      case 'GET_STATUS' when message.destination == 'receiver-0':
        _tellReceiver(request);
      case 'GET_STATUS':
        _tellMedia(request);
      case 'SET_VOLUME':
        volume = ((json['volume'] as Map)['level'] as num).toDouble();
        _tellReceiver(request);
      case 'LOAD':
        final media = (json['media'] as Map).cast<String, dynamic>();
        loaded.add(media);
        if (_media > 0 && _state != 'IDLE') change('IDLE', idleReason: 'INTERRUPTED');
        _media++;
        _state = 'BUFFERING';
        _idleReason = null;
        _tellMedia(request);
        (media['contentId'] as String).contains('broken') ? change('IDLE', idleReason: 'ERROR') : change('PLAYING');
      case 'PAUSE':
        asked.add('PAUSE');
        change('PAUSED');
      case 'STOP':
        asked.add('STOP ${message.destination}');
        if (message.destination == 'receiver-0') {
          running = false;
          _tellReceiver(request);
        } else {
          change('IDLE', idleReason: 'CANCELLED');
        }
    }
  }
}
