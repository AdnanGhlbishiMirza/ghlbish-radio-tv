import 'dart:convert';
import 'dart:typed_data';

/// One message of the Google Cast protocol: JSON text on a named channel between two parties.
///
/// On the wire it is a small protobuf message (cast_channel.proto) after its length in four bytes.
class CastMessage {
  const CastMessage(this.source, this.destination, this.namespace, this.payload);

  final String source, destination, namespace, payload;

  Map<String, dynamic> get json {
    try {
      final value = jsonDecode(payload);
      return value is Map<String, dynamic> ? value : const {};
    } on FormatException {
      return const {};
    }
  }

  Uint8List encode() {
    final body = BytesBuilder()..add(const [0x08, 0]); // protocol_version = CASTV2_1_0
    void text(int field, String value) {
      final bytes = utf8.encode(value);
      body.addByte(field << 3 | 2);
      var length = bytes.length;
      while (length > 0x7f) {
        body.addByte(length & 0x7f | 0x80);
        length >>= 7;
      }
      body
        ..addByte(length)
        ..add(bytes);
    }

    text(2, source);
    text(3, destination);
    text(4, namespace);
    body.add(const [0x28, 0]); // payload_type = STRING
    text(6, payload);
    final message = body.takeBytes();
    return (BytesBuilder()
          ..add((ByteData(4)..setUint32(0, message.length)).buffer.asUint8List())
          ..add(message))
        .takeBytes();
  }

  /// Throws [FormatException] or [RangeError] on bytes that are not a Cast message.
  static CastMessage decode(Uint8List bytes) {
    var at = 0;
    int number() {
      var value = 0;
      for (var shift = 0; shift < 63; shift += 7) {
        final byte = bytes[at++];
        value |= (byte & 0x7f) << shift;
        if (byte < 0x80) return value;
      }
      throw const FormatException('Number too long');
    }

    final texts = <int, String>{};
    while (at < bytes.length) {
      final tag = number();
      switch (tag & 7) {
        case 0:
          number();
        case 2:
          final end = number() + at;
          final value = Uint8List.sublistView(bytes, at, end);
          if (tag >> 3 != 7) texts[tag >> 3] = utf8.decode(value, allowMalformed: true); // 7 is binary
          at = end;
        default:
          throw const FormatException('Unknown field type');
      }
    }
    return CastMessage(texts[2] ?? '', texts[3] ?? '', texts[4] ?? '', texts[6] ?? '');
  }
}

/// Cuts the bytes that arrive from a Cast device into messages.
class CastMessageReader {
  static const _longest = 1 << 20;
  Uint8List _rest = Uint8List(0);

  List<CastMessage> add(List<int> chunk) {
    final bytes = (BytesBuilder()
          ..add(_rest)
          ..add(chunk))
        .takeBytes();
    final messages = <CastMessage>[];
    var at = 0;
    while (bytes.length - at >= 4) {
      final length = ByteData.sublistView(bytes, at).getUint32(0);
      if (length > _longest) throw const FormatException('Message too long');
      if (bytes.length - at - 4 < length) break;
      messages.add(CastMessage.decode(Uint8List.sublistView(bytes, at + 4, at + 4 + length)));
      at += 4 + length;
    }
    _rest = bytes.sublist(at);
    return messages;
  }
}
