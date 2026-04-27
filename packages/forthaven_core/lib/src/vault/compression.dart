import 'dart:typed_data';

import 'package:archive/archive.dart' as a;

/// Deflate (zlib, RFC 1950) wrapper used by `.haven` v2.
///
/// Backed by `package:archive`. On the Dart VM the underlying
/// [a.ZLibEncoder] / [a.ZLibDecoder] delegate to the native `ZLibCodec`;
/// on web they fall back to a pure-Dart implementation. Either way the
/// output is byte-for-byte interchangeable.
///
/// See `DECISIONS/0002-deflate-instead-of-zstd-in-v2.md` for why deflate
/// replaces zstd in v2.
abstract final class Compression {
  /// Default zlib compression level. Mid-range tradeoff between ratio
  /// and CPU cost; matches `package:archive` defaults.
  static const int defaultLevel = 6;

  static Uint8List deflateEncode(Uint8List input, {int level = defaultLevel}) {
    if (input.isEmpty) {
      return Uint8List.fromList(
        const a.ZLibEncoder().encodeBytes(const <int>[], level: level),
      );
    }
    final encoded = const a.ZLibEncoder().encodeBytes(input, level: level);
    return Uint8List.fromList(encoded);
  }

  static Uint8List deflateDecode(Uint8List input) {
    try {
      final decoded = const a.ZLibDecoder().decodeBytes(input);
      return Uint8List.fromList(decoded);
    } on a.ArchiveException catch (e) {
      throw FormatException('deflate decode failed: ${e.message}');
    } on FormatException {
      rethrow;
      // ignore: avoid_catching_errors
    } on StateError catch (e) {
      throw FormatException('deflate decode failed: ${e.message}');
      // ignore: avoid_catching_errors
    } on RangeError catch (e) {
      throw FormatException('deflate decode failed: ${e.message}');
    }
  }
}
