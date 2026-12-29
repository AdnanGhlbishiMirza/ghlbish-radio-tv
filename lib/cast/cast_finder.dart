import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'cast_session.dart';
import 'dlna_finder.dart';

/// Lists the TVs on the network while someone listens. The phone's own service search finds those with
/// Google Cast: NsdManager on Android, Bonjour on iOS. [DlnaFinder] finds the others.
class CastFinder extends ChangeNotifier {
  CastFinder._() {
    _dlna.addListener(notifyListeners);
    _native.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'found':
          final found = (call.arguments as Map).cast<String, Object?>();
          final service = found['service']! as String;
          final name = found['name'] as String? ?? '';
          _found[service] = CastDevice(
            id: found['id'] as String? ?? service,
            name: name.isEmpty ? service : name,
            model: found['model'] as String? ?? '',
            host: found['host']! as String,
            port: found['port']! as int,
          );
        case 'lost':
          _found.remove(call.arguments);
      }
      notifyListeners();
    });
  }

  static final instance = CastFinder._();
  static const _native = MethodChannel('app.bathmubashir/cast');

  final _found = <String, CastDevice>{};

  final _dlna = DlnaFinder();
  bool get searchesDlna => DlnaFinder.possible;

  /// A TV that offers both is listed once, with Cast: it then opens streams without the phone's help.
  List<TvDevice> get devices {
    final cast = {for (final d in _found.values) d.id: d}.values;
    final hosts = {for (final d in cast) d.host};
    return [...cast, ..._dlna.devices.where((d) => !hosts.contains(d.host))]..sort((a, b) => a.name.compareTo(b.name));
  }

  /// Looks afresh each time: a TV found earlier may be off, or at another address.
  Future<void> start() async {
    _found.clear();
    unawaited(_dlna.start());
    await _tell('start');
  }

  Future<void> stop() {
    _dlna.stop();
    return _tell('stop');
  }

  Future<void> _tell(String method) async {
    try {
      await _native.invokeMethod<void>(method);
    } on MissingPluginException {
      // Tests have no native side.
    } on PlatformException catch (e) {
      debugPrint('Cast: can\'t search: $e');
    }
  }
}
