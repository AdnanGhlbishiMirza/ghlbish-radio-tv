import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

/// MPEG transport stream, the packing of TV (ISO/IEC 13818-1): packets of 188 bytes, each belonging to
/// one numbered stream, with tables that say what each number carries.

const _size = 188, _sync = 0x47, _none = 0x1fff;
const _clock = 1 << 33;

/// Where a stream's picture and sound are.
class TsProgram {
  const TsProgram({this.video, this.videoType = 0, this.audio, this.audioType = 0, this.clock});

  final int? video, audio, clock;
  final int videoType, audioType;

  static const aac = 0x0f, h264 = 0x1b, mpegAudio = {0x03, 0x04};
  static const _videoTypes = {0x01, 0x02, 0x10, h264, 0x24};
  static const _audioTypes = {0x03, 0x04, aac, 0x11, 0x81, 0x87};

  /// Reads the tables at the start of [bytes]. Null if there are none.
  static TsProgram? of(Uint8List bytes) {
    int? table;
    for (final at in packets(bytes)) {
      final pid = _pid(bytes, at);
      if (bytes[at + 1] & 0x40 == 0 || (pid != 0 && pid != table)) continue;
      final start = _payload(bytes, at);
      if (start == null) continue;
      final section = start + 1 + bytes[start];
      final limit = at + _size;
      if (section + 12 > limit) continue;
      final end = (section + 3 + _length(bytes, section + 1) - 4).clamp(0, limit);
      if (pid == 0) {
        for (var p = section + 8; p + 4 <= end; p += 4) {
          if (bytes[p] << 8 | bytes[p + 1] != 0) {
            table = _pid(bytes, p + 1);
            break;
          }
        }
        continue;
      }
      int? video, audio;
      var videoType = 0, audioType = 0;
      for (var p = section + 12 + _length(bytes, section + 10); p + 5 <= end; p += 5 + _length(bytes, p + 3)) {
        final type = bytes[p];
        if (video == null && _videoTypes.contains(type)) {
          (video, videoType) = (_pid(bytes, p), type);
        } else if (audio == null && _audioTypes.contains(type)) {
          (audio, audioType) = (_pid(bytes, p), type);
        }
      }
      return TsProgram(
        video: video,
        videoType: videoType,
        audio: audio,
        audioType: audioType,
        clock: _pid(bytes, section + 7),
      );
    }
    return null;
  }

  /// The positions of the packets in [bytes].
  static Iterable<int> packets(Uint8List bytes) sync* {
    var at = 0;
    while (at + _size <= bytes.length) {
      if (bytes[at] == _sync) {
        yield at;
        at += _size;
      } else {
        at++;
      }
    }
  }

  static int _pid(Uint8List b, int at) => (b[at + 1] & 0x1f) << 8 | b[at + 2];
  static int _length(Uint8List b, int at) => (b[at] & 0x0f) << 8 | b[at + 1];

  /// Where a packet's content starts, or null if it has none.
  static int? _payload(Uint8List b, int at) {
    final control = b[at + 3] >> 4 & 3;
    if (control & 1 == 0) return null;
    final start = at + 4 + (control == 3 ? 1 + b[at + 4] : 0);
    return start < at + _size ? start : null;
  }

  /// The moment, on a clock of 90 kHz, at which what starts in this packet is to be decoded.
  static int? _time(Uint8List b, int at) {
    final start = _payload(b, at);
    if (b[at + 1] & 0x40 == 0 || start == null || start + 14 > at + _size) return null;
    if (b[start] != 0 || b[start + 1] != 0 || b[start + 2] != 1) return null;
    final has = b[start + 7] >> 6;
    if (has < 2) return null;
    final p = start + (has == 3 && start + 19 <= at + _size ? 14 : 9);
    return (b[p] >> 1 & 7) << 30 | b[p + 1] << 22 | (b[p + 2] >> 1) << 15 | b[p + 3] << 7 | b[p + 4] >> 1;
  }
}

/// [a] - [b] on a clock that starts over every 26 hours.
int _after(int a, int b) {
  final d = (a - b) % _clock;
  return d >= _clock ~/ 2 ? d - _clock : d;
}

/// Writes packets, numbering them and repeating the tables, so that a TV can join at any point.
class _TsWriter {
  final _out = BytesBuilder(copy: false);
  final _counts = <int, int>{};
  int _sinceTables = 0;

  static const table = 0x1000, video = 0x100, audio = 0x101, clock = 0x102;

  Uint8List? _tables;

  void describe({int? videoType, int? audioType, required int clock}) {
    final streams = [
      if (videoType != null) ...[videoType, 0xe0 | video >> 8, video & 0xff, 0xf0, 0],
      if (audioType != null) ...[audioType, 0xe0 | audio >> 8, audio & 0xff, 0xf0, 0],
    ];
    _tables = Uint8List.fromList([
      ..._table(0, 0, [0, 1, 0xc1, 0, 0, 0, 1, 0xe0 | table >> 8, table & 0xff]),
      ..._table(table, 2, [0, 1, 0xc1, 0, 0, 0xe0 | clock >> 8, clock & 0xff, 0xf0, 0, ...streams]),
    ]);
    _sinceTables = 1 << 20;
  }

  static List<int> _table(int pid, int id, List<int> body) {
    final section = [id, 0xb0, body.length + 4, ...body];
    var crc = 0xffffffff;
    for (final byte in section) {
      crc ^= byte << 24;
      for (var i = 0; i < 8; i++) {
        crc = (crc << 1 ^ (crc & 0x80000000 != 0 ? 0x04c11db7 : 0)) & 0xffffffff;
      }
    }
    final packet = [_sync, 0x40 | pid >> 8, pid & 0xff, 0x10, 0, ...section, crc >> 24, crc >> 16 & 0xff, crc >> 8 & 0xff, crc & 0xff];
    return [...packet, for (var i = packet.length; i < _size; i++) 0xff];
  }

  /// Takes over [packet], to go out as [pid].
  void add(Uint8List packet, int pid) {
    // Tables go before the start of a picture or of a piece of sound, never into the middle of one.
    if (_sinceTables > 200 && packet[1] & 0x40 != 0 && _tables != null) {
      _sinceTables = 0;
      final tables = Uint8List.fromList(_tables!);
      _number(tables, 0, 0);
      _number(tables, _size, table);
      _out.add(tables);
    }
    _sinceTables++;
    packet[1] = packet[1] & 0xe0 | pid >> 8;
    packet[2] = pid & 0xff;
    _number(packet, 0, pid);
    _out.add(packet);
  }

  /// Only packets with content are counted; the others repeat the last number.
  void _number(Uint8List b, int at, int pid) {
    final last = _counts[pid] ?? 15;
    final number = b[at + 3] & 0x10 != 0 ? (last + 1) & 15 : last;
    _counts[pid] = number;
    b[at + 3] = b[at + 3] & 0xf0 | number;
  }

  /// Adds a packet that belongs to nothing.
  void fill(Uint8List packet) => _out.add(packet);

  Uint8List take() => _out.takeBytes();
}

class _Queue {
  final packets = Queue<(Uint8List packet, int pid, int time, int piece)>();
  int? end;
}

/// Joins picture and sound that arrive as separate transport streams into one, in the order in which
/// they are to be shown.
class TsJoiner {
  final _writer = _TsWriter();
  final _video = _Queue(), _audio = _Queue();
  TsProgram? _videoIs, _audioIs;
  bool _aligned = false;
  int _pieces = 0, _videoPieces = 0, _audioPieces = 0;

  static const _second = 90000;

  /// Which of the two is needed next. Goes by their clocks, unless one of them was just set anew.
  bool get wantsVideo {
    final video = _video.end, audio = _audio.end;
    if (video == null) return true;
    if (audio == null) return false;
    final ahead = _after(video, audio);
    return ahead.abs() > 60 * _second ? _videoPieces <= _audioPieces : ahead <= 0;
  }

  void addVideo(Uint8List bytes) {
    _videoPieces++;
    final now = TsProgram.of(bytes);
    if (now?.video != null) _videoIs = now;
    final program = _videoIs;
    if (program == null) throw const FormatException('No picture in the stream');
    final clock = program.clock;
    final own = clock != null && clock != _none && clock != program.video;
    _describe(own);
    _add(_video, bytes, {program.video!: _TsWriter.video, if (own) clock: _TsWriter.clock});
  }

  void addAudio(Uint8List bytes) {
    _audioPieces++;
    final now = TsProgram.of(bytes);
    if (now?.audio != null) _audioIs = now;
    final program = _audioIs;
    if (program == null) throw const FormatException('No sound in the stream');
    _describe(_ownClock);
    _add(_audio, bytes, {program.audio!: _TsWriter.audio});
  }

  /// Drops what comes before the first moment that has both. A TV that finds only one of them at the start
  /// takes the stream for one without the other. Each piece of picture starts with a whole one.
  bool _align() {
    while (_video.packets.isNotEmpty && _audio.packets.isNotEmpty) {
      final video = _video.packets.first, audio = _audio.packets.first;
      final late = _after(audio.$3, video.$3);
      if (late.abs() > 60 * _second || (late >= 0 && late <= _second)) return true;
      if (late < 0) {
        _audio.packets.removeFirst();
      } else {
        _video.packets.removeWhere((p) => p.$4 == video.$4);
      }
    }
    return false;
  }

  bool _ownClock = false;
  (int?, int?, bool)? _described;

  void _describe(bool ownClock) {
    _ownClock = ownClock;
    final now = (_videoIs?.videoType, _audioIs?.audioType, ownClock);
    if (now == _described || now.$1 == null || now.$2 == null) return;
    _described = now;
    _writer.describe(videoType: now.$1, audioType: now.$2, clock: ownClock ? _TsWriter.clock : _TsWriter.video);
  }

  void _add(_Queue queue, Uint8List bytes, Map<int, int> pids) {
    final piece = _pieces++;
    int? time;
    for (final at in TsProgram.packets(bytes)) {
      final pid = pids[TsProgram._pid(bytes, at)];
      if (pid == null) continue;
      if (pid != _TsWriter.clock) time = TsProgram._time(bytes, at) ?? time;
      // The end of something whose start was missed.
      if (time == null && queue.end == null) continue;
      time ??= queue.end;
      queue.packets.add((Uint8List.fromList(Uint8List.sublistView(bytes, at, at + _size)), pid, time!, piece));
    }
    if (time != null) queue.end = time;
  }

  /// What can go out by now: as far as both picture and sound have arrived.
  Uint8List take() {
    if (!_aligned && !(_aligned = _align())) return Uint8List(0);
    while (_video.packets.isNotEmpty && _audio.packets.isNotEmpty) {
      final video = _video.packets.first, audio = _audio.packets.first;
      final ahead = _after(video.$3, audio.$3);
      final videoFirst = ahead.abs() > 60 * _second ? video.$4 < audio.$4 : ahead <= 0;
      final (packet, pid, _, _) = (videoFirst ? _video : _audio).packets.removeFirst();
      _writer.add(packet, pid);
    }
    return _writer.take();
  }
}

/// Takes the sound alone out of a transport stream, as a plain AAC or MP3 stream.
class TsSound {
  TsProgram? _program;
  bool _inside = false;

  Uint8List add(Uint8List bytes) {
    final now = TsProgram.of(bytes);
    if (now?.audio != null) _program = now;
    final out = BytesBuilder(copy: false);
    for (final at in TsProgram.packets(bytes)) {
      if (TsProgram._pid(bytes, at) != _program?.audio) continue;
      var start = TsProgram._payload(bytes, at);
      if (start == null) continue;
      if (bytes[at + 1] & 0x40 != 0 && start + 9 <= at + _size) {
        _inside = true;
        start += 9 + bytes[start + 8];
      }
      if (_inside && start < at + _size) out.add(Uint8List.sublistView(bytes, start, at + _size));
    }
    return out.takeBytes();
  }
}

/// One frame of plain sound: a few hundredths of a second that can be decoded by themselves.
typedef SoundFrame = ({Uint8List bytes, double seconds, int type});

/// Divides a plain AAC or MP3 stream into its frames. A station is joined in the middle of one, and some TVs
/// don't recognise what starts like that.
class SoundCutter {
  Uint8List _rest = Uint8List(0);
  bool _found = false;

  List<SoundFrame> add(List<int> bytes) {
    final all = Uint8List.fromList([..._rest, ...bytes]);
    final frames = <SoundFrame>[];
    var at = 0;
    while (at + 7 <= all.length) {
      final head = _head(all, at);
      if (head == null) {
        _found = false;
        at++;
        continue;
      }
      final (length, seconds, type) = head;
      // Sound can look like the start of a frame by chance, but then no other follows it.
      if (at + length + (_found ? 0 : 7) > all.length) break;
      if (!_found && _head(all, at + length)?.$3 != type) {
        at++;
        continue;
      }
      _found = true;
      frames.add((bytes: Uint8List.sublistView(all, at, at + length), seconds: seconds, type: type));
      at += length;
    }
    _rest = all.sublist(at);
    return frames;
  }

  static const _aacRates = [96000, 88200, 64000, 48000, 44100, 32000, 24000, 22050, 16000, 12000, 11025, 8000, 7350];
  static const _mp3Rates = [44100, 48000, 32000];
  static const _kilobits = {
    (1, 3): [32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320],
    (1, 2): [32, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 384],
    (2, 3): [8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160],
    (2, 2): [8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160],
  };

  /// The length in bytes, the time it lasts, and its type in a transport stream.
  static (int, double, int)? _head(Uint8List b, int at) {
    if (b[at] != 0xff || b[at + 1] & 0xe0 != 0xe0) return null;
    if (b[at + 1] & 0xf6 == 0xf0) {
      final rate = b[at + 2] >> 2 & 15;
      final length = (b[at + 3] & 3) << 11 | b[at + 4] << 3 | b[at + 5] >> 5;
      if (rate >= _aacRates.length || length < 8) return null;
      return (length, 1024 * ((b[at + 6] & 3) + 1) / _aacRates[rate], TsProgram.aac);
    }
    // MPEG 1, 2 or 2.5; layer 3 or 2.
    final version = b[at + 1] >> 3 & 3, layer = 4 - (b[at + 1] >> 1 & 3);
    final kilobits = b[at + 2] >> 4, rateAt = b[at + 2] >> 2 & 3;
    if (version == 1 || layer == 4 || layer == 1 || kilobits == 0 || kilobits == 15 || rateAt == 3) return null;
    final first = version == 3;
    final rate = _mp3Rates[rateAt] ~/ (first ? 1 : (version == 2 ? 2 : 4));
    final samples = layer == 3 && !first ? 576 : 1152;
    final length = samples ~/ 8 * _kilobits[(first ? 1 : 2, layer)]![kilobits - 1] * 1000 ~/ rate + (b[at + 2] >> 1 & 1);
    return (length, samples / rate, first ? 0x03 : 0x04);
  }
}

/// Packs plain sound into a transport stream with a black picture, which makes a TV channel of a radio
/// station. TVs open those even where they refuse endless sound, or know AAC only as the sound of video.
class SoundToTs {
  final _writer = _TsWriter();
  final _cutter = SoundCutter();
  int? _type;

  /// How much sound and how many pictures there were so far; sound on a clock of 90 kHz.
  double _time = 0;
  int _pictures = 0;

  /// Packets without content per picture, for about 1.5 Mbit/s. TVs wait for a certain amount of data before
  /// they start, which would take radio by itself half a minute.
  static const _filling = 36;
  static final _filler = Uint8List(_size)
    ..fillRange(0, _size, 0xff)
    ..setAll(0, [_sync, _none >> 8, _none & 0xff, 0x10]);

  Uint8List add(List<int> bytes) {
    for (final frame in _cutter.add(bytes)) {
      if (_type != frame.type) {
        _writer.describe(videoType: TsProgram.h264, audioType: _type = frame.type, clock: _TsWriter.video);
      }
      for (; _pictures * 3600 <= _time; _pictures++) {
        _add(_TsWriter.video, 0xe0, _black[_pictures % _black.length], _pictures * 3600);
        for (var i = 0; i < _filling; i++) {
          _writer.fill(_filler);
        }
      }
      _add(_TsWriter.audio, 0xc0, frame.bytes, _time.round());
      _time += frame.seconds * 90000;
    }
    return _writer.take();
  }

  void _add(int pid, int kind, Uint8List frame, int time) {
    // Shown a little after the clock says it arrives, so that there is time to decode it.
    final clock = time % _clock, shown = (clock + 45000) % _clock;
    final length = frame.length + 8;
    final content = Uint8List.fromList([
      0, 0, 1, kind, length >> 8, length & 0xff, 0x84, 0x80, 5, //
      0x21 | shown >> 29 & 0x0e, shown >> 22 & 0xff, 1 | shown >> 14 & 0xfe, shown >> 7 & 0xff, 1 | shown << 1 & 0xfe,
      ...frame,
    ]);
    for (var at = 0; at < content.length;) {
      final first = at == 0;
      // The clock itself travels with the pictures.
      final head = [
        if (first && pid == _TsWriter.video) ...[
          0x50, clock >> 25 & 0xff, clock >> 17 & 0xff, clock >> 9 & 0xff, clock >> 1 & 0xff, (clock & 1) << 7 | 0x7e, 0, //
        ],
      ];
      final room = _size - 4 - (head.isEmpty ? 0 : head.length + 1);
      final part = content.length - at < room ? content.length - at : room;
      final fill = _size - 4 - part;
      final packet = Uint8List(_size)
        ..[0] = _sync
        ..[1] = first ? 0x40 : 0
        ..[3] = fill > 0 ? 0x30 : 0x10;
      if (fill > 0) {
        packet[4] = fill - 1;
        if (fill > 1) {
          packet.fillRange(5, 4 + fill, 0xff);
          packet[5] = 0;
          packet.setAll(5, head);
        }
      }
      packet.setRange(_size - part, _size, content, at);
      _writer.add(packet, pid);
      at += part;
    }
  }

  /// One second of black in H.264, 640×360 at 25 pictures a second (made with x264), picture by picture.
  static final _black = () {
    final all = base64.decode(
      'AAAAAQkQAAAAAWdNQB7YkCgL/lwEQAAAAwBAAAAMg8WLiYAAAAABaOiMPLIAAAFliIQM//727L4FNhTIUJcRLMXaSnA+KqSAgHc0'
      'wAAAAwAAAwAABIRT+ionVsXUeAAAAwJaAI4DRB2hXRFxCBHBniWEKHSMoAAAAwAAAwAAAwAAAwAAD9kAAAABCTAAAAFBmjsQz/6e'
      'EAAAAwAABvQAAAABCTAAAAFBmlfhDJlMIZ/+nhAAAAMAAAb1AAAAAQkwAAABQZpyeEPJlMCGf/6eEAAAAwAABvQAAAABCTAAAAFB'
      'mpL4Q/JlMAhn//6eEAAAAwAABvUAAAABCTAAAAFBmrN4Q/yZTACGf/6eEAAAAwAABvUAAAABCTAAAAFBmtP4Q/8mUwAIZ//+nhAA'
      'AAMAAAb1AAAAAQkwAAABQZrvCH/5MpgAEM/+nhAAAAMAAAb1AAAAAQkwAAABQZsRPhD//JlMAAIZ//6eEAAAAwAABvQAAAABCTAA'
      'AAFBmzE+EP/8mUwAAhn//p4QAAADAAAG9AAAAAEJMAAAAUGbUT4Q//yZTAACGf/+nhAAAAMAAAb1AAAAAQkwAAABQZtxPhD//JlM'
      'AAIZ//6eEAAAAwAABvQAAAABCTAAAAFBm5E+EP/8mUwAAhn//p4QAAADAAAG9AAAAAEJMAAAAUGbsT4Q//yZTAACGf/+nhAAAAMA'
      'AAb1AAAAAQkwAAABQZvRPhD//JlMAAIZ//6eEAAAAwAABvUAAAABCTAAAAFBm/E+EP/8mUwAAhn//p4QAAADAAAG9QAAAAEJMAAA'
      'AUGaET4Q//yZTAACGf/+nhAAAAMAAAb0AAAAAQkwAAABQZoxPhD//JlMAAIZ//6eEAAAAwAABvQAAAABCTAAAAFBmlE+EP/8mUwA'
      'Ahn//p4QAAADAAAG9QAAAAEJMAAAAUGacT4Q//yZTAACGf/+nhAAAAMAAAb0AAAAAQkwAAABQZqRPhD//JlMAAIZ//6eEAAAAwAA'
      'BvQAAAABCTAAAAFBmrE+EP/8mUwAAhn//p4QAAADAAAG9QAAAAEJMAAAAUGa0T4Q//yZTAACF//+jLAAAAMAAAb8AAAAAQkwAAAB'
      'QZrxPhD//JlMAAIX//6MsAAAAwAABv0AAAABCTAAAAFBmxE+EP/8mUwAAhX//jhAAAADAAAbMQ=='
    );
    // Each picture starts with an access unit delimiter.
    final starts = [
      for (var i = 0; i + 4 < all.length; i++)
        if (all[i] == 0 && all[i + 1] == 0 && all[i + 2] == 0 && all[i + 3] == 1 && all[i + 4] & 0x1f == 9) i,
    ];
    return [
      for (final (i, start) in starts.indexed) all.sublist(start, i + 1 < starts.length ? starts[i + 1] : all.length),
    ];
  }();
}

/// Lowers what H.264 pictures say they demand from level 4.2 to 4.1, in place. Many stations claim 4.2 for
/// pictures that keep within 4.1, and TVs from around 2014 are only specified up to that.
void lowerLevel(Uint8List bytes) {
  final program = TsProgram.of(bytes);
  if (program?.videoType != TsProgram.h264) return;
  for (final at in TsProgram.packets(bytes)) {
    if (TsProgram._pid(bytes, at) != program!.video || bytes[at + 1] & 0x40 == 0) continue;
    for (var i = TsProgram._payload(bytes, at) ?? at + _size; i + 6 < at + _size; i++) {
      if (bytes[i] != 0 || bytes[i + 1] != 0 || bytes[i + 2] != 1 || bytes[i + 3] & 0x1f != 7) continue;
      if (bytes[i + 6] == 42) bytes[i + 6] = 41;
      break;
    }
  }
}

/// Cuts a transport stream into pieces that each start with a whole picture, as HLS wants them.
class TsCutter {
  TsCutter({this.seconds = 2});

  /// The least that a piece lasts.
  final double seconds;

  final _piece = BytesBuilder();
  final _tables = <int, Uint8List>{};
  Uint8List _rest = Uint8List(0);
  TsProgram? _program;
  int? _start;

  /// The finished pieces, each with its length in seconds.
  List<(Uint8List, double)> add(List<int> bytes) {
    final all = Uint8List.fromList([..._rest, ...bytes]);
    final done = <(Uint8List, double)>[];
    _program = TsProgram.of(all) ?? _program;
    var end = 0;
    for (final at in TsProgram.packets(all)) {
      end = at + _size;
      final pid = TsProgram._pid(all, at), packet = Uint8List.sublistView(all, at, at + _size);
      // The two tables; anything else with content that starts here has its own mark.
      if (pid == 0 || (_tables.containsKey(0) && _isMap(all, at))) _tables[pid == 0 ? 0 : 1] = Uint8List.fromList(packet);
      final time = pid == _program?.video ? TsProgram._time(all, at) : null;
      if (time != null && _startsPicture(all, at)) {
        final start = _start;
        final length = start == null ? 0.0 : _after(time, start) / 90000;
        if (start == null) {
          _piece.clear();
          _open(time);
        } else if (length >= seconds || length < 0) {
          done.add((_piece.takeBytes(), length > 0 && length < 60 ? length : seconds));
          _open(time);
        }
      }
      if (_start != null) _piece.add(packet);
    }
    _rest = Uint8List.fromList(Uint8List.sublistView(all, end));
    return done;
  }

  void _open(int time) {
    _start = time;
    for (final table in [?_tables[0], ?_tables[1]]) {
      _piece.add(table);
    }
  }

  static bool _isMap(Uint8List b, int at) {
    final start = TsProgram._payload(b, at);
    return b[at + 1] & 0x40 != 0 && start != null && b[start] == 0 && start + 1 < at + _size && b[start + 1] == 2;
  }

  /// H.264 repeats its description before each picture that stands alone; others mark the packet.
  static bool _startsPicture(Uint8List b, int at) {
    if (b[at + 3] & 0x20 != 0 && b[at + 4] > 0 && b[at + 5] & 0x40 != 0) return true;
    for (var i = TsProgram._payload(b, at) ?? at + _size; i + 3 < at + _size; i++) {
      if (b[i] == 0 && b[i + 1] == 0 && b[i + 2] == 1 && b[i + 3] & 0x1f == 7) return true;
    }
    return false;
  }
}
