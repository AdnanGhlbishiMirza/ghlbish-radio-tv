import 'package:http/http.dart' as http;

import '../models/station.dart';

/// A TV, or another player, found on the network.
abstract class TvDevice {
  const TvDevice({required this.id, required this.name, required this.host, this.model = ''});

  final String id, name, model, host;

  /// The way of sending streams, where the list should name it.
  String get method => '';

  /// The stream comes from the phone, which then has to stay in the network.
  bool get viaPhone => false;

  TvSession session();
}

enum CastState { loading, playing, paused, ended, failed }

class CastException implements Exception {
  const CastException(this.message);
  final String message;
  @override
  String toString() => 'CastException: $message';
}

/// Directs one TV.
abstract class TvSession {
  TvDevice get device;

  void Function(CastState state)? onState;

  /// From 0 to 1.
  void Function(double level)? onVolume;

  /// The device left: another app took it over, it was switched off, or the network is gone.
  void Function()? onClosed;

  double? volume;

  /// What the TV did with the last stream, for whoever has to find out why it didn't play.
  String? get report => null;

  Future<void> connect();

  /// Opens one of a station's links, and completes once it plays. Throws if the TV can't play it.
  /// A later call, or [stop], takes the place of one that is still opening.
  Future<void> open(Station station, String url, http.Client client, {required String title, required String subtitle});

  void pause();

  /// Closes the stream; the device stays connected.
  void stop();

  void setVolume(double level);

  /// Stops the TV and lets go of it.
  Future<void> close();
}
