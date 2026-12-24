import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'cast_session.dart';

/// Lists the Cast devices on the network while someone listens. The phone's own service search does the
/// work: NsdManager on Android, Bonjour on iOS.
class CastFinder extends ChangeNotifier {
  CastFinder._() {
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

  List<CastDevice> get devices =>
      {for (final d in _found.values) d.id: d}.values.toList()..sort((a, b) => a.name.compareTo(b.name));

  /// Looks afresh each time: a TV found earlier may be off, or at another address.
  Future<void> start() async {
    _found.clear();
    await _tell('start');
  }

  Future<void> stop() => _tell('stop');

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
