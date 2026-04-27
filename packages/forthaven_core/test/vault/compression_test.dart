import 'dart:convert';
import 'dart:typed_data';

import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

void main() {
  group('Compression', () {
    test('deflate round-trip on highly compressible input', () {
      final pt = Uint8List.fromList(utf8.encode('hello world ' * 100));
      final ct = Compression.deflateEncode(pt);
      expect(ct.length, lessThan(pt.length));
      final back = Compression.deflateDecode(ct);
      expect(back, equals(pt));
    });

    test('deflate round-trip on empty input', () {
      final ct = Compression.deflateEncode(Uint8List(0));
      final back = Compression.deflateDecode(ct);
      expect(back, isEmpty);
    });

    test('deflate round-trip on random-like (incompressible) input', () {
      final pt = Uint8List(4096);
      for (var i = 0; i < pt.length; i++) {
        pt[i] = (i * 1103515245 + 12345) & 0xFF;
      }
      final ct = Compression.deflateEncode(pt);
      final back = Compression.deflateDecode(ct);
      expect(back, equals(pt));
    });

    test('decode garbage throws FormatException', () {
      final junk = Uint8List.fromList(
        List<int>.generate(64, (i) => (i * 7 + 3) & 0xFF),
      );
      expect(
        () => Compression.deflateDecode(junk),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
