// ignore_for_file: cascade_invocations

import 'dart:typed_data';

import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

void main() {
  group('Argon2idParams', () {
    test('production has m=65536, t=3, p=4, hashLength=32', () {
      final p = Argon2idParams.production();
      expect(p.memoryKiB, equals(65536));
      expect(p.iterations, equals(3));
      expect(p.parallelism, equals(4));
      expect(p.hashLength, equals(32));
    });

    test('mobileLowEnd has m=19456, t=2, p=1', () {
      final p = Argon2idParams.mobileLowEnd();
      expect(p.memoryKiB, equals(19456));
      expect(p.iterations, equals(2));
      expect(p.parallelism, equals(1));
    });

    test('encode produces 16 bytes (m|t|p|reserved, BE 4-byte each)', () {
      final p = Argon2idParams.production();
      final bytes = p.encode();
      expect(bytes.length, equals(16));
      // memoryKiB = 65536 = 0x00010000 BE
      expect(bytes.sublist(0, 4), equals([0x00, 0x01, 0x00, 0x00]));
      // iterations = 3
      expect(bytes.sublist(4, 8), equals([0x00, 0x00, 0x00, 0x03]));
      // parallelism = 4
      expect(bytes.sublist(8, 12), equals([0x00, 0x00, 0x00, 0x04]));
      // reserved = 0
      expect(bytes.sublist(12, 16), equals([0, 0, 0, 0]));
    });

    test('decode is the inverse of encode for all factory presets', () {
      for (final p in [
        Argon2idParams.production(),
        Argon2idParams.mobileLowEnd(),
        Argon2idParams.fast(),
      ]) {
        final round = Argon2idParams.decode(p.encode());
        expect(round.memoryKiB, equals(p.memoryKiB));
        expect(round.iterations, equals(p.iterations));
        expect(round.parallelism, equals(p.parallelism));
      }
    });

    test('decode rejects buffers of wrong length', () {
      expect(
        () => Argon2idParams.decode(Uint8List(15)),
        throwsArgumentError,
      );
    });
  });

  group('Argon2id (fast params)', () {
    test('derives a key of the requested length deterministically', () async {
      final argon = Argon2id();
      final password = SecureBytes.fromList(
        Uint8List.fromList('correct horse battery staple'.codeUnits),
      );
      final salt = Uint8List.fromList(List<int>.generate(32, (i) => i));
      final params = Argon2idParams.fast();

      final keyA = await argon.deriveKey(
        password: password,
        salt: salt,
        params: params,
      );
      final keyB = await argon.deriveKey(
        password: SecureBytes.fromList(password.bytes),
        salt: salt,
        params: params,
      );

      expect(keyA.length, equals(32));
      expect(keyA.bytes, equals(keyB.bytes));

      keyA.dispose();
      keyB.dispose();
      password.dispose();
    });

    test('different salts yield different keys for the same password',
        () async {
      final argon = Argon2id();
      final password = SecureBytes.fromList('hunter2'.codeUnits);
      final saltA = Uint8List(32)..[0] = 0xAA;
      final saltB = Uint8List(32)..[0] = 0xBB;
      final params = Argon2idParams.fast();

      final keyA = await argon.deriveKey(
        password: password,
        salt: saltA,
        params: params,
      );
      final keyB = await argon.deriveKey(
        password: SecureBytes.fromList(password.bytes),
        salt: saltB,
        params: params,
      );

      expect(keyA.bytes, isNot(equals(keyB.bytes)));

      keyA.dispose();
      keyB.dispose();
      password.dispose();
    });

    test('regression vector — fast params freeze a known output', () async {
      // Locked output for cryptography package Argon2id at fast params.
      // Regenerate this vector explicitly when bumping the cryptography
      // package major version (treat it as a behavioural contract).
      final argon = Argon2id();
      final password = SecureBytes.fromList(
        List<int>.filled(32, 0x01),
      );
      final salt = Uint8List.fromList(List<int>.filled(16, 0x02));
      final params = Argon2idParams.fast();

      final key = await argon.deriveKey(
        password: password,
        salt: salt,
        params: params,
      );

      const expectedHex = <int>[
        0xdb, 0x28, 0x35, 0x94, 0x94, 0x25, 0xcb, 0x7f, //
        0x74, 0xac, 0xac, 0x57, 0x6a, 0xdf, 0xb5, 0x4d, //
        0x92, 0x53, 0x77, 0xb6, 0x1d, 0xff, 0x9d, 0x0e, //
        0xf7, 0x2d, 0xf8, 0x40, 0xa1, 0x02, 0x2e, 0x59, //
      ];
      expect(key.bytes, equals(expectedHex));

      key.dispose();
      password.dispose();
    });
  });
}
