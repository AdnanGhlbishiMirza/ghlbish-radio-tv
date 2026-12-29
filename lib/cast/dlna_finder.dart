import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:xml/xml.dart';

import 'dlna_session.dart';
import 'tv.dart';

/// A TV that plays what another device offers it (DLNA, or UPnP MediaRenderer), such as the LG ones.
class DlnaDevice extends TvDevice {
  const DlnaDevice({
    required super.id,
    required super.name,
    required super.host,
    required this.player,
    super.model,
    this.sound,
    this.formats,
  });

  /// Each with the version it speaks.
  final DlnaService player;
  final DlnaService? sound, formats;

  @override
  String get method => 'DLNA';

  @override
  bool get viaPhone => true;

  @override
  TvSession session() => DlnaSession(this);

  /// Reads the description a TV gives of itself at [location]. Null if it can't play anything.
  static DlnaDevice? parse(String text, Uri location) {
    Iterable<XmlElement> named(XmlNode node, String name) => node.descendantElements.where((e) => e.localName == name);
    String of(XmlNode node, String name) =>
        node.childElements.where((e) => e.localName == name).firstOrNull?.innerText.trim() ?? '';
    final document = XmlDocument.parse(text);
    final device = named(document, 'device').where((d) => of(d, 'deviceType').contains(':MediaRenderer:')).firstOrNull;
    if (device == null) return null;
    final base = Uri.tryParse(named(document, 'URLBase').firstOrNull?.innerText.trim() ?? '');
    DlnaService? service(String name) {
      for (final service in named(device, 'service')) {
        final type = of(service, 'serviceType');
        if (type.contains(':$name:')) {
          return DlnaService(type, (base != null && base.hasAuthority ? base : location).resolve(of(service, 'controlURL')));
        }
      }
      return null;
    }

    final player = service('AVTransport');
    if (player == null) return null;
    final name = of(device, 'friendlyName'), maker = of(device, 'manufacturer'), model = of(device, 'modelName');
    final brand = maker.split(RegExp(r'[\s,.]')).first;
    return DlnaDevice(
      id: of(device, 'UDN'),
      name: name.isEmpty ? location.host : name,
      model: model.toLowerCase().contains(brand.toLowerCase()) ? model : '$brand $model'.trim(),
      host: location.host,
      player: player,
      sound: service('RenderingControl'),
      formats: service('ConnectionManager'),
    );
  }
}

class DlnaService {
  const DlnaService(this.type, this.control);
  final String type;
  final Uri control;
}

/// Asks the network for such TVs (SSDP). Does nothing on iOS, where Apple has to permit an app to do so.
class DlnaFinder extends ChangeNotifier {
  static final _group = InternetAddress('239.255.255.250');
  static const _port = 1900;
  static bool get possible => defaultTargetPlatform != TargetPlatform.iOS;

  final _found = <String, DlnaDevice>{};
  final _asked = <Uri>{};
  final _sockets = <RawDatagramSocket>[];
  Timer? _again;
  int _search = 0;

  Iterable<DlnaDevice> get devices => _found.values;

  Future<void> start() async {
    stop();
    _found.clear();
    _asked.clear();
    if (!possible) return;
    final search = _search;
    try {
      // The TV may be on another network than the one the phone prefers, so ask on each.
      for (final interface in await NetworkInterface.list(type: InternetAddressType.IPv4)) {
        for (final address in interface.addresses) {
          final socket = await RawDatagramSocket.bind(address, 0);
          if (search != _search) return socket.close();
          _sockets.add(socket..multicastHops = 4);
          socket.listen((event) {
            if (event != RawSocketEvent.read) return;
            if (socket.receive() case final answer?) hear(utf8.decode(answer.data, allowMalformed: true));
          }, onError: (Object e) => debugPrint('DLNA: $e'));
        }
      }
    } on Exception catch (e) {
      debugPrint('DLNA: can\'t search: $e');
    }
    if (search != _search) return;
    // Messages get lost, and TVs may take long to wake up.
    var round = 0;
    _ask();
    _again = Timer.periodic(const Duration(seconds: 2), (_) {
      if (++round < 4 || round % 5 == 0) _ask();
    });
  }

  void stop() {
    _search++;
    _again?.cancel();
    for (final socket in _sockets) {
      socket.close();
    }
    _sockets.clear();
  }

  void _ask() {
    for (final target in const ['device:MediaRenderer:1', 'service:AVTransport:1']) {
      final message = utf8.encode(
        'M-SEARCH * HTTP/1.1\r\nHOST: ${_group.address}:$_port\r\nMAN: "ssdp:discover"\r\nMX: 2\r\n'
        'ST: urn:schemas-upnp-org:$target\r\n\r\n',
      );
      for (final socket in _sockets) {
        try {
          socket.send(message, _group, _port);
        } on Exception catch (e) {
          debugPrint('DLNA: can\'t ask: $e');
        }
      }
    }
  }

  @visibleForTesting
  Future<void> hear(String answer) async {
    final link = RegExp(r'^location:\s*(\S+)', caseSensitive: false, multiLine: true).firstMatch(answer)?[1];
    final location = Uri.tryParse(link ?? '');
    if (location == null || !location.isScheme('http') || !_asked.add(location)) return;
    final search = _search;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final response = await (await client.getUrl(location)).close().timeout(const Duration(seconds: 5));
      final text = await utf8.decodeStream(response).timeout(const Duration(seconds: 5));
      final device = DlnaDevice.parse(text, location);
      if (device == null || search != _search) return;
      _found[device.id] = device;
      notifyListeners();
    } on Exception catch (e) {
      debugPrint('DLNA: $location: $e');
      _asked.remove(location);
    } finally {
      client.close(force: true);
    }
  }
}
