import 'dart:typed_data';

import 'package:cryptography/cryptography.dart' as c;
import 'package:forthaven_core/src/crypto/secure_bytes.dart';
import 'package:meta/meta.dart';

/// Argon2id calibration parameters.
///
/// Memory is in KiB. The encoded form is fixed at 16 bytes
/// (`m|t|p|reserved`, each a 4-byte big-endian unsigned integer) and
/// is stored verbatim in the `.haven` file header.
@immutable
final class Argon2idParams {
  const Argon2idParams({
    required this.memoryKiB,
    required this.iterations,
    required this.parallelism,
    this.hashLength = 32,
  })  : assert(memoryKiB > 0, 'memoryKiB must be positive'),
        assert(iterations > 0, 'iterations must be positive'),
        assert(parallelism > 0, 'parallelism must be positive'),
        assert(hashLength > 0, 'hashLength must be positive');

  /// Desktop default per design §4.3 (m=64 MiB, t=3, p=4).
  factory Argon2idParams.production() => const Argon2idParams(
        memoryKiB: 65536,
        iterations: 3,
        parallelism: 4,
      );

  /// Mobile low-end default per design §4.3 (m=19 MiB, t=2, p=1).
  factory Argon2idParams.mobileLowEnd() => const Argon2idParams(
        memoryKiB: 19456,
        iterations: 2,
        parallelism: 1,
      );

  /// Reduced parameters for fast unit tests. Not for production use.
  @visibleForTesting
  factory Argon2idParams.fast() => const Argon2idParams(
        memoryKiB: 8192,
        iterations: 1,
        parallelism: 1,
      );

  /// Decode a 16-byte buffer produced by [encode].
  ///
  /// Decoded values are validated against safe bounds. Out-of-range
  /// inputs (likely the result of a corrupted or tampered header) throw
  /// [ArgumentError] before they can reach the Argon2 implementation,
  /// which may crash natively on extreme parameters.
  factory Argon2idParams.decode(Uint8List bytes) {
    if (bytes.length != 16) {
      throw ArgumentError.value(
        bytes.length,
        'bytes.length',
        'KDF_PARAMS must be exactly 16 bytes',
      );
    }
    final view = ByteData.sublistView(bytes);
    final memoryKiB = view.getUint32(0);
    final iterations = view.getUint32(4);
    final parallelism = view.getUint32(8);

    // Hard bounds (design §4.3): defend against tampered headers and
    // pathological inputs that would crash the underlying Argon2.
    const minMemoryKiB = 1024; // 1 MiB
    const maxMemoryKiB = 4 * 1024 * 1024; // 4 GiB
    const maxIterations = 100;
    const maxParallelism = 256;
    if (memoryKiB < minMemoryKiB || memoryKiB > maxMemoryKiB) {
      throw ArgumentError.value(
        memoryKiB,
        'memoryKiB',
        'out of supported range [$minMemoryKiB, $maxMemoryKiB]',
      );
    }
    if (iterations < 1 || iterations > maxIterations) {
      throw ArgumentError.value(
        iterations,
        'iterations',
        'out of supported range [1, $maxIterations]',
      );
    }
    if (parallelism < 1 || parallelism > maxParallelism) {
      throw ArgumentError.value(
        parallelism,
        'parallelism',
        'out of supported range [1, $maxParallelism]',
      );
    }

    return Argon2idParams(
      memoryKiB: memoryKiB,
      iterations: iterations,
      parallelism: parallelism,
    );
  }

  final int memoryKiB;
  final int iterations;
  final int parallelism;
  final int hashLength;

  /// Encode as 16 bytes (`m|t|p|reserved` BE, 4 bytes each).
  Uint8List encode() {
    final out = ByteData(16)
      ..setUint32(0, memoryKiB)
      ..setUint32(4, iterations)
      ..setUint32(8, parallelism)
      ..setUint32(12, 0);
    return out.buffer.asUint8List();
  }
}

/// Argon2id key derivation wrapper.
///
/// Delegates to `package:cryptography`'s pure-Dart implementation. At
/// the Flutter app layer, calling `FlutterCryptography.enable()` swaps
/// in native FFI implementations transparently.
final class Argon2id {
  Argon2id();

  Future<SecureBytes> deriveKey({
    required SecureBytes password,
    required Uint8List salt,
    required Argon2idParams params,
  }) async {
    final algorithm = c.Argon2id(
      memory: params.memoryKiB,
      parallelism: params.parallelism,
      iterations: params.iterations,
      hashLength: params.hashLength,
    );
    final secret = c.SecretKey(password.bytes);
    final derived = await algorithm.deriveKey(
      secretKey: secret,
      nonce: salt,
    );
    final keyBytes = await derived.extractBytes();
    return SecureBytes.fromList(keyBytes);
  }
}
