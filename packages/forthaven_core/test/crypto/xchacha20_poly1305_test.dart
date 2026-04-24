// ignore_for_file: cascade_invocations

import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart' as c;
import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

void main() {
  group('XChaCha20Poly1305', () {
    final aead = XChaCha20Poly1305();

    test('round-trip with random key, nonce, plaintext, AAD', () async {
      final rng = Random.secure();
      final key = SecureBytes.fromList(
        List<int>.generate(32, (_) => rng.nextInt(256)),
      );
      final nonce = Uint8List.fromList(
        List<int>.generate(24, (_) => rng.nextInt(256)),
      );
      final plaintext = Uint8List.fromList(
        List<int>.generate(1024, (_) => rng.nextInt(256)),
      );
      final aad = Uint8List.fromList(
        List<int>.generate(64, (_) => rng.nextInt(256)),
      );

      final ct = await aead.encrypt(
        key: key,
        nonce: nonce,
        plaintext: plaintext,
        aad: aad,
      );

      // Output is ciphertext (== plaintext.length) + 16-byte tag.
      expect(ct.length, equals(plaintext.length + 16));

      final pt = await aead.decrypt(
        key: SecureBytes.fromList(key.bytes),
        nonce: nonce,
        ciphertextWithTag: ct,
        aad: aad,
      );
      expect(pt, equals(plaintext));

      key.dispose();
    });

    test('empty plaintext round-trip', () async {
      final key = SecureBytes.fromList(List<int>.filled(32, 0x42));
      final nonce = Uint8List.fromList(List<int>.filled(24, 0x24));
      final aad = Uint8List(0);

      final ct = await aead.encrypt(
        key: key,
        nonce: nonce,
        plaintext: Uint8List(0),
        aad: aad,
      );
      expect(ct.length, equals(16)); // tag only

      final pt = await aead.decrypt(
        key: SecureBytes.fromList(key.bytes),
        nonce: nonce,
        ciphertextWithTag: ct,
        aad: aad,
      );
      expect(pt, isEmpty);
      key.dispose();
    });

    test('1 MiB plaintext round-trip', () async {
      final rng = Random.secure();
      final key = SecureBytes.fromList(
        List<int>.generate(32, (_) => rng.nextInt(256)),
      );
      final nonce = Uint8List.fromList(
        List<int>.generate(24, (_) => rng.nextInt(256)),
      );
      final plaintext = Uint8List(1024 * 1024);
      for (var i = 0; i < plaintext.length; i++) {
        plaintext[i] = i & 0xFF;
      }

      final ct = await aead.encrypt(
        key: key,
        nonce: nonce,
        plaintext: plaintext,
        aad: Uint8List(0),
      );
      final pt = await aead.decrypt(
        key: SecureBytes.fromList(key.bytes),
        nonce: nonce,
        ciphertextWithTag: ct,
        aad: Uint8List(0),
      );
      expect(pt, equals(plaintext));
      key.dispose();
    });

    test('tampering with ciphertext byte fails authentication', () async {
      final key = SecureBytes.fromList(List<int>.filled(32, 1));
      final nonce = Uint8List.fromList(List<int>.filled(24, 2));
      final pt = Uint8List.fromList(List<int>.generate(64, (i) => i));

      final ct = await aead.encrypt(
        key: key,
        nonce: nonce,
        plaintext: pt,
        aad: Uint8List(0),
      );
      // Flip a bit in the first ciphertext byte.
      ct[0] ^= 0x01;

      expect(
        () => aead.decrypt(
          key: SecureBytes.fromList(key.bytes),
          nonce: nonce,
          ciphertextWithTag: ct,
          aad: Uint8List(0),
        ),
        throwsA(isA<c.SecretBoxAuthenticationError>()),
      );
      key.dispose();
    });

    test('tampering with the tag fails authentication', () async {
      final key = SecureBytes.fromList(List<int>.filled(32, 1));
      final nonce = Uint8List.fromList(List<int>.filled(24, 2));
      final pt = Uint8List.fromList(List<int>.generate(16, (i) => i));

      final ct = await aead.encrypt(
        key: key,
        nonce: nonce,
        plaintext: pt,
        aad: Uint8List(0),
      );
      // Flip a bit in the last byte (tag region).
      ct[ct.length - 1] ^= 0x01;

      expect(
        () => aead.decrypt(
          key: SecureBytes.fromList(key.bytes),
          nonce: nonce,
          ciphertextWithTag: ct,
          aad: Uint8List(0),
        ),
        throwsA(isA<c.SecretBoxAuthenticationError>()),
      );
      key.dispose();
    });

    test('decrypt with wrong key fails authentication', () async {
      final key = SecureBytes.fromList(List<int>.filled(32, 1));
      final wrongKey = SecureBytes.fromList(List<int>.filled(32, 2));
      final nonce = Uint8List.fromList(List<int>.filled(24, 0));
      final pt = Uint8List.fromList([1, 2, 3, 4, 5]);

      final ct = await aead.encrypt(
        key: key,
        nonce: nonce,
        plaintext: pt,
        aad: Uint8List(0),
      );

      expect(
        () => aead.decrypt(
          key: wrongKey,
          nonce: nonce,
          ciphertextWithTag: ct,
          aad: Uint8List(0),
        ),
        throwsA(isA<c.SecretBoxAuthenticationError>()),
      );
      key.dispose();
      wrongKey.dispose();
    });

    test('decrypt with wrong AAD fails authentication', () async {
      final key = SecureBytes.fromList(List<int>.filled(32, 1));
      final nonce = Uint8List.fromList(List<int>.filled(24, 0));
      final pt = Uint8List.fromList([1, 2, 3]);
      final aadGood = Uint8List.fromList([0xAA]);
      final aadBad = Uint8List.fromList([0xBB]);

      final ct = await aead.encrypt(
        key: key,
        nonce: nonce,
        plaintext: pt,
        aad: aadGood,
      );

      expect(
        () => aead.decrypt(
          key: SecureBytes.fromList(key.bytes),
          nonce: nonce,
          ciphertextWithTag: ct,
          aad: aadBad,
        ),
        throwsA(isA<c.SecretBoxAuthenticationError>()),
      );
      key.dispose();
    });

    test('encrypt rejects nonces shorter than 24 bytes', () async {
      final key = SecureBytes.fromList(List<int>.filled(32, 0));
      expect(
        () => aead.encrypt(
          key: key,
          nonce: Uint8List(12),
          plaintext: Uint8List(0),
          aad: Uint8List(0),
        ),
        throwsArgumentError,
      );
      key.dispose();
    });

    test('encrypt rejects keys not 32 bytes', () async {
      final shortKey = SecureBytes.fromList(List<int>.filled(16, 0));
      expect(
        () => aead.encrypt(
          key: shortKey,
          nonce: Uint8List(24),
          plaintext: Uint8List(0),
          aad: Uint8List(0),
        ),
        throwsArgumentError,
      );
      shortKey.dispose();
    });
  });
}
