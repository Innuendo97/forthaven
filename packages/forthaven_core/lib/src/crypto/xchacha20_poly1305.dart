import 'dart:typed_data';

import 'package:cryptography/cryptography.dart' as c;
import 'package:forthaven_core/src/crypto/secure_bytes.dart';

/// XChaCha20-Poly1305 AEAD wrapper.
///
/// Output of [encrypt] is `ciphertext || tag`, where `tag` is the
/// trailing 16-byte Poly1305 authenticator. [decrypt] expects the same
/// concatenated layout.
final class XChaCha20Poly1305 {
  XChaCha20Poly1305();

  static const int _nonceLength = 24;
  static const int _keyLength = 32;
  static const int _tagLength = 16;

  final c.Xchacha20 _algorithm = c.Xchacha20.poly1305Aead();

  Future<Uint8List> encrypt({
    required SecureBytes key,
    required Uint8List nonce,
    required Uint8List plaintext,
    required Uint8List aad,
  }) async {
    _checkKey(key);
    _checkNonce(nonce);

    final box = await _algorithm.encrypt(
      plaintext,
      secretKey: c.SecretKey(key.bytes),
      nonce: nonce,
      aad: aad,
    );

    final out = Uint8List(box.cipherText.length + _tagLength)
      ..setRange(0, box.cipherText.length, box.cipherText)
      ..setRange(
        box.cipherText.length,
        box.cipherText.length + _tagLength,
        box.mac.bytes,
      );
    return out;
  }

  Future<Uint8List> decrypt({
    required SecureBytes key,
    required Uint8List nonce,
    required Uint8List ciphertextWithTag,
    required Uint8List aad,
  }) async {
    _checkKey(key);
    _checkNonce(nonce);
    if (ciphertextWithTag.length < _tagLength) {
      throw ArgumentError.value(
        ciphertextWithTag.length,
        'ciphertextWithTag.length',
        'must be at least $_tagLength bytes (tag only)',
      );
    }

    final ctLen = ciphertextWithTag.length - _tagLength;
    final cipherText = Uint8List.sublistView(ciphertextWithTag, 0, ctLen);
    final tag = Uint8List.sublistView(ciphertextWithTag, ctLen);

    final box = c.SecretBox(
      cipherText,
      nonce: nonce,
      mac: c.Mac(tag),
    );

    final pt = await _algorithm.decrypt(
      box,
      secretKey: c.SecretKey(key.bytes),
      aad: aad,
    );
    return Uint8List.fromList(pt);
  }

  void _checkKey(SecureBytes key) {
    if (key.length != _keyLength) {
      throw ArgumentError.value(
        key.length,
        'key.length',
        'must be exactly $_keyLength bytes',
      );
    }
  }

  void _checkNonce(Uint8List nonce) {
    if (nonce.length != _nonceLength) {
      throw ArgumentError.value(
        nonce.length,
        'nonce.length',
        'must be exactly $_nonceLength bytes',
      );
    }
  }
}
