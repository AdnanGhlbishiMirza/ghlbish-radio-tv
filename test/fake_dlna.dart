import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:xml/xml.dart';

/// Answers like a TV with DLNA, and really fetches what it is given.
class FakeDlna {
  FakeDlna._(this._server) {
    _server.listen(_answer);
  }

  static Future<FakeDlna> start() async => FakeDlna._(await HttpServer.bind(address, 0));

  /// Not the address of the phone, or a mix-up of the two would go unnoticed.
  static const address = '127.0.0.2';

  final HttpServer _server;
  Uri get location => Uri.parse('http://$address:${_server.port}/desc.xml');

  String sink = 'http-get:*:audio/mpeg:DLNA.ORG_PN=MP3,http-get:*:video/mpeg:*,http-get:*:video/mp2t:*';

  /// Types it only finds out it can't play once it has them.
  Set<String> refuses = {};

  /// Some TVs answer Play only when the picture is there.
  bool slowToAnswer = false;

  /// Behaves like LG's: stays "about to play" after a stream it can't open, refuses anything else until it
  /// has been told to stop three times, and hangs up on every other first call.
  bool stubborn = false;
  int _stops = 0, _calls = 0;

  /// Reads playlists, and nothing else.
  bool wantsPieces = false;

  /// Wants to know how long a stream is.
  bool wantsLength = false;

  /// The actions asked for, in order, without the questions.
  final asked = <String>[];
  String state = 'NO_MEDIA_PRESENT';
  int volume = 30;
  String? uri, metadata;
  HttpHeaders? headers;
  final received = BytesBuilder();
  HttpClient? _fetching;
  bool _early = true;

  static const description = '''<?xml version="1.0"?><root xmlns="urn:schemas-upnp-org:device-1-0"><device>
<deviceType>urn:schemas-upnp-org:device:MediaRenderer:1</deviceType><friendlyName>[TV] Hall &amp; Co</friendlyName>
<manufacturer>LG Electronics.</manufacturer><modelName>42LB650V</modelName><UDN>uuid:1</UDN><serviceList>
<service><serviceType>urn:schemas-upnp-org:service:AVTransport:1</serviceType><controlURL>/av</controlURL></service>
<service><serviceType>urn:schemas-upnp-org:service:ConnectionManager:1</serviceType><controlURL>/cm</controlURL></service>
<service><serviceType>urn:schemas-upnp-org:service:RenderingControl:1</serviceType><controlURL>/rc</controlURL></service>
</serviceList></device></root>''';

  Future<void> close() async {
    _stop();
    await _server.close(force: true);
  }

  /// Someone uses the TV's own remote control.
  void stopByRemote() {
    _stop();
    state = 'STOPPED';
  }

  void _stop() {
    _fetching?.close(force: true);
    _fetching = null;
  }

  Future<void> _fetch() async {
    final client = _fetching = HttpClient();
    try {
      final head = await (await client.openUrl('HEAD', Uri.parse(uri!))).close();
      await head.drain<void>();
      final response = await (await client.getUrl(Uri.parse(uri!))).close();
      headers = response.headers;
      await for (final bytes in response) {
        final playlist = response.headers.value('content-type')!.contains('mpegurl');
        if (refuses.contains(response.headers.value('content-type')) ||
            wantsPieces != playlist ||
            (wantsLength && response.contentLength < 0)) {
          if (!stubborn) state = 'STOPPED';
          _stops = 0;
          return _stop();
        }
        if (playlist) {
          for (final name in utf8.decode(bytes).split('\n').where((l) => l.isNotEmpty && !l.startsWith('#'))) {
            final piece = await (await client.getUrl(Uri.parse(uri!).resolve(name))).close();
            await piece.forEach(received.add);
          }
          state = 'PLAYING';
          return;
        }
        received.add(bytes);
        state = 'PLAYING';
      }
      if (_fetching == client) state = 'STOPPED';
    } on Exception {
      // Cut off by the next one.
    }
  }

  Future<void> _answer(HttpRequest request) async {
    final body = await utf8.decodeStream(request);
    final response = request.response;
    if (request.uri.path == '/desc.xml') {
      response.write(description);
      return response.close();
    }
    final action = RegExp(r'^".+:(\w+):1#(\w+)"$').firstMatch(request.headers.value('soapaction')!)!;
    final given = {for (final e in XmlDocument.parse(body).descendantElements) e.localName: e.innerText};
    String? fault;
    var answer = '';
    if (stubborn && _calls++ % 5 == 2) {
      (await response.detachSocket(writeHeaders: false)).destroy();
      return;
    }
    final stuck = stubborn && state == 'LG_TRANSITIONING' && _fetching == null;
    switch (action[2]) {
      case 'GetProtocolInfo':
        answer = '<Source></Source><Sink>$sink</Sink>';
      case 'GetVolume':
        answer = '<CurrentVolume>$volume</CurrentVolume>';
      case 'SetVolume':
        volume = int.parse(given['DesiredVolume']!);
      case 'GetTransportInfo':
        answer = '<CurrentTransportState>$state</CurrentTransportState>';
      case 'SetAVTransportURI':
        asked.add('Set');
        if (stuck) {
          fault = '701';
          break;
        }
        uri = given['CurrentURI'];
        metadata = given['CurrentURIMetaData'];
        _early = true;
      case 'Play':
        asked.add('Play');
        if (_early) {
          _early = false;
          fault = '701';
        } else {
          state = 'LG_TRANSITIONING';
          received.clear();
          unawaited(_fetch());
          if (slowToAnswer) return;
        }
      case 'Stop':
        asked.add('Stop');
        if (state == 'NO_MEDIA_PRESENT') fault = '701';
        _stop();
        if (!stuck || ++_stops >= 3) state = 'STOPPED';
    }
    if (fault != null) {
      response.statusCode = 500;
      answer = '<s:Fault><detail><UPnPError><errorCode>$fault</errorCode></UPnPError></detail></s:Fault>';
    }
    response.write('<s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/"><s:Body>'
        '<u:${action[2]}Response xmlns:u="x">$answer</u:${action[2]}Response></s:Body></s:Envelope>');
    await response.close();
  }
}
