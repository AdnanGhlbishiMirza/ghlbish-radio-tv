import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

import '../models/station.dart';
import 'dlna_finder.dart';
import 'live_source.dart';
import 'relay.dart';
import 'tv.dart';

/// Plays streams on a DLNA TV. Such TVs fetch one plain download over http, so the phone fetches the
/// station and hands it on through [Relay]: it has to stay in the network while the TV plays.
class DlnaSession extends TvSession {
  DlnaSession(this.device, {this.pace = const Duration(seconds: 1), this.patience = const Duration(seconds: 40)});

  @override
  final DlnaDevice device;

  /// How often the TV is asked how it is doing while it opens a stream; three times less often after that.
  final Duration pace;

  /// How long it may take to open one. Some TVs first ask whoever watches for permission.
  final Duration patience;

  final _client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
  late final _relay = Relay()..log = _note;
  String _phone = '';

  /// What the TV says it plays; empty if it doesn't say.
  Set<String> _types = {};

  /// How it took each kind of stream before. Kept while the app runs, as finding it takes time.
  static final _took = <(String, Packing), _Wrapping>{};

  final _notes = <String>[];
  final _clock = Stopwatch()..start();

  void _note(String line) {
    debugPrint('DLNA: $line');
    if (_notes.length < 80) _notes.add('${_clock.elapsed.inSeconds}s $line');
  }

  @override
  String get report {
    final types = _types.where((t) => RegExp('mpeg|mp2t|mp4|aac|adts|matroska').hasMatch(t)).toList()..sort();
    return ['${device.model} (${device.name})', 'plays: ${types.isEmpty ? '?' : types.join(', ')}', ..._notes].join('\n');
  }

  int _openings = 0;
  bool _playing = false, _closed = false;
  int _silent = 0, _round = 0, _volumeSet = 0;
  Timer? _watch;
  CastState? _state;

  @override
  Future<void> connect() async {
    try {
      await _findPhone();
      volume = await _askVolume();
      if (device.formats case final formats?) {
        try {
          final sink = (await _ask(formats, 'GetProtocolInfo'))['Sink'] ?? '';
          _types = {
            for (final entry in sink.split(','))
              if (entry.trim().split(':') case ['http-get', _, final type, ...]) type.toLowerCase(),
          };
        } on Exception catch (e) {
          debugPrint('DLNA: formats unknown: $e');
        }
      }
      // Fails unless the TV is there and answers.
      await _ask(device.player, 'GetTransportInfo', having: {'InstanceID': '0'});
      await _relay.start();
    } catch (_) {
      _client.close(force: true);
      await _relay.close();
      rethrow;
    }
    _watch = Timer.periodic(pace * 3, (_) => unawaited(_look()));
  }

  /// The phone's own address in the TV's network. It changes when the phone joins another access point, and
  /// a phone has several, such as those of mobile data and a VPN.
  Future<void> _findPhone() async {
    final tv = InternetAddress(device.host).rawAddress;
    int alike(InternetAddress own) {
      var bits = 0;
      for (var i = 0; i < 32; i++) {
        final mask = 0x80 >> i % 8;
        if (own.rawAddress[i ~/ 8] & mask != tv[i ~/ 8] & mask) break;
        bits++;
      }
      return bits;
    }

    final own = [
      for (final i in await NetworkInterface.list(type: InternetAddressType.IPv4, includeLoopback: true)) ...i.addresses,
    ]..sort((a, b) => alike(b) - alike(a));
    Object? problem;
    for (final address in own) {
      try {
        // Only one from which the TV can be reached can be reached by the TV.
        final way = await Socket.connect(
          device.host,
          device.player.control.port,
          sourceAddress: address,
          timeout: const Duration(seconds: 6),
        );
        way.destroy();
        _phone = address.address;
        return;
      } on SocketException catch (e) {
        problem ??= e;
      }
    }
    throw CastException('No way to the TV: $problem');
  }

  Future<double?> _askVolume() async {
    final sound = device.sound;
    if (sound == null) return null;
    try {
      final answer = await _ask(sound, 'GetVolume', having: {'InstanceID': '0', 'Channel': 'Master'});
      final level = int.tryParse(answer['CurrentVolume'] ?? '');
      return level == null ? null : (level / 100).clamp(0, 1).toDouble();
    } on DlnaFault {
      return null;
    }
  }

  @override
  Future<void> open(Station station, String url, http.Client client, {required String title, required String subtitle}) async {
    final opening = ++_openings;
    _playing = false;
    void check() {
      if (opening != _openings || _closed) throw const CastException('Replaced');
    }

    _notes.clear();
    _clock.reset();
    final LiveSource source;
    try {
      source = await LiveSource.of(station, url, client);
    } on Exception catch (e) {
      _note('station: $e');
      rethrow;
    }
    check();
    await _findPhone();
    _note('TV ${device.host}, phone $_phone');
    final kind = (device.id, source.packing);
    var missed = 0, first = true;
    for (final wrapping in _wrappings(source)) {
      check();
      _note('try $wrapping');
      try {
        await _load(source, wrapping, title: title, subtitle: subtitle, check: check, patience: first ? patience : patience ~/ 2);
        _note('plays');
        _took[kind] = wrapping;
        _state = CastState.playing;
        _playing = true;
        return;
      } on _Refused catch (e) {
        first = false;
        _note('$e');
        // Another form is no use to a TV that can't reach the phone.
        if (!_relay.fetched && e.waited && ++missed >= 2) break;
      } on CastException catch (e) {
        _note('$e');
        rethrow;
      }
    }
    _relay.withdraw();
    throw const CastException('The TV took none of the forms');
  }

  /// The ways to present a stream, likeliest first.
  List<_Wrapping> _wrappings(LiveSource source) {
    bool known(String type) => _types.contains(type);
    // Lists of formats leave things out, so what is not on one is still tried, only later.
    List<String> sorted(List<String> types) => [...types.where(known), ...types.where((t) => !known(t))];
    List<_Wrapping> inTs({bool sound = false}) {
      final types = sorted(const ['video/mp2t', 'video/mpeg', 'video/vnd.dlna.mpeg-tts']);
      return [
        _Wrapping(types[0], asVideo: sound),
        _Wrapping(types[1], asVideo: sound),
        // Newer LG TVs open such playlists themselves.
        _Wrapping('application/vnd.apple.mpegurl', asVideo: sound, features: null, delivery: Delivery.pieces),
        _Wrapping(types[0], asVideo: sound, features: null, delivery: Delivery.sized),
        _Wrapping(types[1], asVideo: sound, features: null, delivery: Delivery.sized),
      ];
    }

    List<_Wrapping> plain(String type) => [
      _Wrapping(type),
      _Wrapping(type, features: null, delivery: Delivery.sized),
    ];
    final ways = switch (source.packing) {
      Packing.transportStream => inTs(),
      // A TV that plays video surely plays this; the LG ones of 2014 call endless MP3 unrecognisable.
      Packing.mp3 when _types.isEmpty || _types.any((t) => t.startsWith('video/')) => [
        inTs(sound: true).first,
        ...plain('audio/mpeg'),
        ...inTs(sound: true).skip(1),
      ],
      Packing.mp3 => plain('audio/mpeg'),
      Packing.aac => () {
        final types = sorted(const ['audio/vnd.dlna.adts', 'audio/aac', 'audio/x-aac']);
        return known(types.first) ? [...plain(types.first), ...inTs(sound: true)] : inTs(sound: true);
      }(),
      Packing.other => plain(source.contentType.isEmpty ? 'video/mpeg' : source.contentType),
    };
    final took = _took[(device.id, source.packing)];
    return [?took, ...ways.where((w) => w != took)];
  }

  static const _here = {'InstanceID': '0'};

  /// Makes the TV let go of what it had. LG TVs hang on to a stream that they could not open, and then
  /// refuse any other until told to stop, several times over.
  Future<void> _clear(void Function() check) async {
    _relay.withdraw();
    for (var i = 0; i < 20; i++) {
      try {
        await _ask(device.player, 'Stop', having: _here);
      } on Exception catch (e) {
        // Mostly that nothing was playing.
        if (i == 0) _note('$e');
      }
      check();
      try {
        final state = await _transportState();
        if (state != 'TRANSITIONING' && state != 'PLAYING') return;
        if (i == 0) _note('still $state');
      } on Exception catch (e) {
        _note('$e');
      }
      await Future<void>.delayed(pace);
      check();
    }
  }

  Future<void> _load(
    LiveSource source,
    _Wrapping wrapping, {
    required String title,
    required String subtitle,
    required void Function() check,
    required Duration patience,
  }) async {
    await _clear(check);
    final address = _relay.offer(
      source,
      host: _phone,
      contentType: wrapping.type,
      features: wrapping.features,
      asVideo: wrapping.asVideo,
      delivery: wrapping.delivery,
    );
    try {
      await _ask(device.player, 'SetAVTransportURI', having: {
        ..._here,
        'CurrentURI': address,
        'CurrentURIMetaData': _describe(address, wrapping, title: title, by: subtitle),
      }, wait: patience);
    } on DlnaFault catch (e) {
      throw _Refused('$e');
    }
    check();

    // Some TVs answer only once the picture is there, others never do; the state tells.
    DlnaFault? fault;
    var answered = false;
    void play() {
      answered = false;
      fault = null;
      unawaited(
        _ask(device.player, 'Play', having: {..._here, 'Speed': '1'}, wait: patience).then<void>(
          (_) => answered = true,
          onError: (Object e) {
            answered = true;
            fault = e is DlnaFault ? e : null;
            if (e is! DlnaFault) _note('Play: $e');
          },
        ),
      );
    }

    play();
    final spent = Stopwatch()..start();
    var faults = 0, stopped = 0, playing = 0;
    var last = '';
    while (spent.elapsed < patience) {
      await Future<void>.delayed(pace);
      check();
      if (_relay.lost) throw const CastException('The station is gone');
      if (fault != null) {
        // Too early for it, mostly: it is still looking at the address.
        if (++faults > 3) throw _Refused('$fault');
        play();
        continue;
      }
      final String state;
      try {
        state = await _transportState();
      } on DlnaFault {
        rethrow;
      } on Exception {
        continue;
      }
      check();
      if (state != last) _note(last = state);
      // A moment of playing may still end in a refusal.
      playing = state == 'PLAYING' && _relay.fetched ? playing + 1 : 0;
      if (playing >= 2) return;
      if (playing > 0) continue;
      if (state == 'PAUSED_PLAYBACK' && answered) play();
      // It may still report how it was before.
      stopped = (state == 'STOPPED' || state == 'NO_MEDIA_PRESENT') && answered ? stopped + 1 : 0;
      if (stopped >= 6) throw const _Refused('The TV stopped');
      // LG TVs that can't make sense of a stream leave it, but go on saying that they are about to play.
      final rest = wrapping.delivery == Delivery.pieces ? pace * 15 : pace * 6;
      if ((_relay.idle ?? Duration.zero) > rest) throw const _Refused('The TV left the stream');
    }
    // Some never get their state right. One that keeps fetching is playing.
    final before = _relay.sent;
    await Future<void>.delayed(pace * 5);
    check();
    if (before > 500000 && _relay.sent > before) return;
    throw _Refused(_relay.fetched ? 'The TV did not start' : 'The TV did not come for the stream', waited: true);
  }

  static String _describe(String address, _Wrapping wrapping, {required String title, required String by}) {
    const escape = HtmlEscape(HtmlEscapeMode.element);
    final _Wrapping(:type, :features) = wrapping;
    final kind = type.startsWith('audio/') ? 'audioItem.musicTrack' : 'videoItem';
    return '<DIDL-Lite xmlns="urn:schemas-upnp-org:metadata-1-0/DIDL-Lite/" xmlns:dc="http://purl.org/dc/elements/1.1/" '
        'xmlns:upnp="urn:schemas-upnp-org:metadata-1-0/upnp/"><item id="1" parentID="0" restricted="1">'
        '<dc:title>${escape.convert(title)}</dc:title>'
        '${by.isEmpty ? '' : '<dc:creator>${escape.convert(by)}</dc:creator>'}'
        '<upnp:class>object.item.$kind</upnp:class>'
        '<res protocolInfo="http-get:*:$type:${features ?? '*'}">$address</res></item></DIDL-Lite>';
  }

  Future<String> _transportState() async =>
      // LG has states of its own, such as LG_TRANSITIONING.
      ((await _ask(device.player, 'GetTransportInfo', having: _here))['CurrentTransportState'] ?? '').replaceFirst('LG_', '');

  bool _looking = false;

  /// Follows what is done with the TV's own remote control, and notices when the TV is gone.
  Future<void> _look() async {
    if (_looking || _closed) return;
    _looking = true;
    final opening = _openings;
    try {
      final state = await _transportState();
      _silent = 0;
      if (_closed) return;
      if (_playing && opening == _openings) {
        final now = switch (state) {
          'PLAYING' => CastState.playing,
          'PAUSED_PLAYBACK' => CastState.paused,
          'STOPPED' || 'NO_MEDIA_PRESENT' => _relay.lost ? CastState.failed : CastState.ended,
          _ => CastState.loading,
        };
        if (now == CastState.failed || now == CastState.ended) _playing = false;
        if (now != _state) onState?.call(_state = now);
      }
      if (_round++ % 2 == 0) {
        final set = _volumeSet;
        final level = await _askVolume();
        // Not while the user turns it, or the slider would jump back.
        if (level != null && level != volume && set == _volumeSet && !_closed) onVolume?.call(volume = level);
      }
    } on DlnaFault {
      _silent = 0;
    } on Exception catch (e) {
      debugPrint('DLNA: no answer: $e');
      if (++_silent < 4 || _closed) return;
      _shut();
      await _relay.close();
      onClosed?.call();
    } finally {
      _looking = false;
    }
  }

  /// Live streams have nothing to go back to, and TVs don't expect a pause in them.
  @override
  void pause() => stop();

  @override
  void stop() {
    _openings++;
    _playing = false;
    _relay.withdraw();
    _tell(device.player, 'Stop', _here);
  }

  @override
  void setVolume(double level) {
    _volumeSet++;
    volume = level.clamp(0, 1).toDouble();
    if (device.sound case final sound?) {
      _tell(sound, 'SetVolume', {..._here, 'Channel': 'Master', 'DesiredVolume': '${(volume! * 100).round()}'});
    }
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _openings++;
    _closed = true;
    _watch?.cancel();
    _relay.withdraw();
    try {
      await _ask(device.player, 'Stop', having: _here, wait: const Duration(seconds: 3));
    } on Exception {
      // It was gone, or had stopped.
    }
    _shut();
    await _relay.close();
  }

  void _shut() {
    _closed = true;
    _playing = false;
    _watch?.cancel();
    _client.close(force: true);
  }

  void _tell(DlnaService service, String action, Map<String, String> arguments) => unawaited(
    _ask(service, action, having: arguments).then<void>((_) {}, onError: (Object e) => debugPrint('DLNA: $action: $e')),
  );

  /// Calls one of the TV's functions. Throws a [DlnaFault] if it answers that it can't.
  Future<Map<String, String>> _ask(
    DlnaService service,
    String action, {
    Map<String, String> having = const {},
    Duration wait = const Duration(seconds: 6),
  }) async {
    const escape = HtmlEscape(HtmlEscapeMode.element);
    final body = utf8.encode(
      '<?xml version="1.0" encoding="utf-8"?>\r\n'
      '<s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/" s:encodingStyle="http://schemas.xmlsoap.org/soap/encoding/">'
      '<s:Body><u:$action xmlns:u="${service.type}">'
      '${[for (final MapEntry(:key, :value) in having.entries) '<$key>${escape.convert(value)}</$key>'].join()}'
      '</u:$action></s:Body></s:Envelope>',
    );
    Future<Map<String, String>> ask() async {
      final request = await _client.postUrl(service.control);
      request.headers
        ..add('SOAPACTION', '"${service.type}#$action"', preserveHeaderCase: true)
        ..add('Content-Type', 'text/xml; charset="utf-8"', preserveHeaderCase: true);
      // TVs close idle connections without a word, so each call has its own.
      request.persistentConnection = false;
      request.contentLength = body.length;
      request.add(body);
      final response = await request.close();
      final text = await utf8.decodeStream(response);
      Iterable<XmlElement> elements;
      try {
        elements = XmlDocument.parse(text).descendantElements.where((e) => e.childElements.isEmpty);
      } on XmlException {
        elements = const [];
      }
      final values = {for (final e in elements) e.localName: e.innerText};
      if (response.statusCode >= 400) {
        throw DlnaFault('$action: ${values['errorCode'] ?? response.statusCode} ${values['errorDescription'] ?? ''}');
      }
      return values;
    }

    try {
      return await ask().timeout(wait);
    } on IOException {
      // LG TVs at times hang up instead of answering.
      return ask().timeout(wait);
    }
  }
}

/// The TV answered, but with an error.
class DlnaFault extends CastException {
  const DlnaFault(super.message);
}

/// The TV would not play a stream in the form it was given.
class _Refused extends CastException {
  const _Refused(super.message, {this.waited = false});

  /// It had all the time it could need.
  final bool waited;
}

@immutable
class _Wrapping {
  const _Wrapping(this.type, {this.asVideo = false, this.features = streaming, this.delivery = Delivery.endless});

  /// Streaming, resumable by the TV after a stall, DLNA 1.5; and no jumping about.
  static const streaming = 'DLNA.ORG_OP=00;DLNA.ORG_CI=0;DLNA.ORG_FLAGS=01700000000000000000000000000000';

  final String type;
  final bool asVideo;

  /// What is said about the stream beyond its type; null for nothing.
  final String? features;
  final Delivery delivery;

  @override
  String toString() => [type, delivery.name, if (asVideo) 'black picture', if (features != null) 'dlna'].join(' ');
  @override
  bool operator ==(Object other) => other is _Wrapping && other.toString() == toString();
  @override
  int get hashCode => toString().hashCode;
}
