import 'dart:typed_data';

import 'package:archive/archive.dart' as a;

/// Deflate (zlib, RFC 1950) wrapper used by `.haven` v2.
///
/// Backed by `package:archive`. On the Dart VM the underlying encoder
/// and decoder delegate to the native `ZLibCodec`; on web they fall
/// back to a pure-Dart implementation. Output is byte-compatible
/// either way.
///
/// See `DECISIONS/0002-deflate-instead-of-zstd-in-v2.md` for why
/// deflate replaces zstd in v2.
abstract final class Compression {
  /// Default zlib compression level. Mid-range tradeoff between ratio
  /// and CPU cost; matches `package:archive` defaults.
  static const int defaultLevel = 6;

  static Uint8List deflateEncode(Uint8List input, {int level = defaultLevel}) {
    final encoded = const a.ZLibEncoder().encodeBytes(input, level: level);
    return Uint8List.fromList(encoded);
  }

  /// Decompresses [input] (expected zlib-wrapped deflate). Any failure
  /// from the underlying decoder is rethrown as a [FormatException]
  /// so callers see one consistent failure mode regardless of platform.
  static Uint8List deflateDecode(Uint8List input) {
    try {
      final decoded = const a.ZLibDecoder().decodeBytes(input);
      return Uint8List.fromList(decoded);
      // ignore: avoid_catches_without_on_clauses, avoid_catching_errors
    } catch (e) {
      throw FormatException('deflate decode failed: $e');
    }
  }
}
