// ignore_for_file: cascade_invocations

import 'dart:typed_data';

import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

void main() {
  group('SecureBytes', () {
    test('allocates a zero-initialized buffer of the requested length', () {
      final secure = SecureBytes.allocate(16);
      expect(secure.length, equals(16));
      expect(secure.bytes, equals(Uint8List(16)));
      secure.dispose();
    });

    test('fromList copies the source and does not retain a reference', () {
      final source = Uint8List.fromList(List<int>.generate(8, (i) => i + 1));
      final secure = SecureBytes.fromList(source);

      expect(secure.bytes, equals(source));

      // Mutating the source must not affect the SecureBytes copy.
      source.fillRange(0, source.length, 0xFF);
      expect(secure.bytes, isNot(equals(source)));
      expect(
        secure.bytes,
        equals(Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8])),
      );

      secure.dispose();
    });

    test('zeroes the underlying buffer on dispose', () {
      final secure = SecureBytes.allocate(32);
      // Capture the underlying buffer reference BEFORE disposing.
      final buffer = secure.bytes;
      buffer.fillRange(0, buffer.length, 0xAB);
      expect(buffer.every((b) => b == 0xAB), isTrue);

      secure.dispose();

      // The captured buffer must now be all zeros.
      expect(buffer.every((b) => b == 0x00), isTrue);
    });

    test('dispose is idempotent', () {
      final secure = SecureBytes.allocate(8);
      secure.dispose();
      expect(secure.dispose, returnsNormally);
      expect(secure.isDisposed, isTrue);
    });

    test('accessing bytes after dispose throws SecureBytesDisposedError', () {
      final secure = SecureBytes.allocate(4);
      secure.dispose();
      expect(() => secure.bytes, throwsA(isA<SecureBytesDisposedError>()));
      expect(() => secure.length, returnsNormally); // length is safe to read
    });
  });
}
