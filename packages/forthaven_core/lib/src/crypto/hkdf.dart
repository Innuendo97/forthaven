import 'dart:typed_data';

import 'package:cryptography/cryptography.dart' as c;
import 'package:forthaven_core/src/crypto/secure_bytes.dart';

/// HKDF-SHA256 wrapper (RFC 5869).
abstract final class Hkdf {
  static Future<Uint8List> deriveSha256({
    required SecureBytes ikm,
    required Uint8List salt,
    required Uint8List info,
    int length = 32,
  }) async {
    if (length <= 0) {
      throw ArgumentError.value(length, 'length', 'must be positive');
    }
    final algorithm = c.Hkdf(
      hmac: c.Hmac.sha256(),
      outputLength: length,
    );
    final derived = await algorithm.deriveKey(
      secretKey: c.SecretKey(ikm.bytes),
      nonce: salt,
      info: info,
    );
    final out = await derived.extractBytes();
    return Uint8List.fromList(out);
  }
}
