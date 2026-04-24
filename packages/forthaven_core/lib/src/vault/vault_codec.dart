import 'dart:convert';
import 'dart:typed_data';

/// JSON codec with deterministic key ordering.
///
/// Encoding sorts every map's keys alphabetically (recursively),
/// emits UTF-8 with no whitespace, and preserves list order.
abstract final class VaultCodec {
  static Uint8List encodeDeterministic(Object? value) {
    final sorted = _sortRecursively(value);
    final s = jsonEncode(sorted);
    return Uint8List.fromList(utf8.encode(s));
  }

  static Object? decodeJson(Uint8List bytes) {
    if (bytes.isEmpty) {
      throw const FormatException('VaultCodec.decodeJson: empty input');
    }
    return jsonDecode(utf8.decode(bytes));
  }

  static Object? _sortRecursively(Object? v) {
    if (v is Map) {
      final keys = v.keys.cast<String>().toList()..sort();
      final out = <String, Object?>{};
      for (final k in keys) {
        out[k] = _sortRecursively(v[k]);
      }
      return out;
    }
    if (v is List) {
      return [for (final item in v) _sortRecursively(item)];
    }
    return v;
  }
}
