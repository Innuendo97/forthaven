import 'dart:math';
import 'dart:typed_data';

import 'package:forthaven_core/src/crypto/argon2id.dart';
import 'package:forthaven_core/src/crypto/hkdf.dart';
import 'package:forthaven_core/src/crypto/secure_bytes.dart';
import 'package:forthaven_core/src/crypto/xchacha20_poly1305.dart';
import 'package:forthaven_core/src/model/vault.dart';
import 'package:forthaven_core/src/vault/compression.dart';
import 'package:forthaven_core/src/vault/vault_codec.dart';
import 'package:forthaven_core/src/vault/vault_format.dart';

/// Encodes a [Vault] into the binary `.haven` v2 format.
///
/// By default the JSON payload is compressed with deflate (zlib) before
/// encryption. Set [useCompression] to `false` to emit a v2 file with
/// `COMPRESSION_ID = NONE` (still v2; the byte is present, marked as
/// uncompressed). v1 files are no longer produced; readers continue to
/// accept them.
final class VaultWriter {
  VaultWriter({Random? random, this.useCompression = true})
      : _random = random ?? Random.secure();

  final Random _random;
  final bool useCompression;
  final Argon2id _argon = Argon2id();
  final XChaCha20Poly1305 _aead = XChaCha20Poly1305();

  Future<Uint8List> encode({
    required Vault vault,
    required SecureBytes passphrase,
    required Argon2idParams params,
  }) async {
    final salt = _randomBytes(VaultFormat.saltLength);
    final nonce = _randomBytes(VaultFormat.nonceLength);

    final masterKey = await _argon.deriveKey(
      password: passphrase,
      salt: salt,
      params: params,
    );
    try {
      final dataKeyBytes = await Hkdf.deriveSha256(
        ikm: masterKey,
        salt: salt,
        info: Uint8List.fromList(VaultFormat.hkdfInfoData.codeUnits),
      );
      final dataKey = SecureBytes.fromList(dataKeyBytes);
      try {
        final json = VaultCodec.encodeDeterministic(vault.toJson());
        final compressionId = useCompression
            ? VaultFormat.compressionIdDeflate
            : VaultFormat.compressionIdNone;
        final plaintext =
            useCompression ? Compression.deflateEncode(json) : json;

        final header = _buildHeader(
          params: params,
          salt: salt,
          compressionId: compressionId,
          nonce: nonce,
          ciphertextLen: plaintext.length,
        );

        final ctWithTag = await _aead.encrypt(
          key: dataKey,
          nonce: nonce,
          plaintext: plaintext,
          aad: header,
        );

        final out = Uint8List(header.length + ctWithTag.length)
          ..setRange(0, header.length, header)
          ..setRange(
            header.length,
            header.length + ctWithTag.length,
            ctWithTag,
          );
        return out;
      } finally {
        dataKey.dispose();
      }
    } finally {
      masterKey.dispose();
    }
  }

  Uint8List _randomBytes(int length) {
    final out = Uint8List(length);
    for (var i = 0; i < length; i++) {
      out[i] = _random.nextInt(256);
    }
    return out;
  }

  Uint8List _buildHeader({
    required Argon2idParams params,
    required Uint8List salt,
    required int compressionId,
    required Uint8List nonce,
    required int ciphertextLen,
  }) {
    final header = Uint8List(VaultFormat.headerLengthV2)
      ..setRange(
        VaultFormat.magicOffset,
        VaultFormat.magicOffset + VaultFormat.magicLength,
        VaultFormat.magic,
      )
      ..[VaultFormat.kdfIdOffset] = VaultFormat.kdfIdArgon2id
      ..setRange(
        VaultFormat.kdfParamsOffset,
        VaultFormat.kdfParamsOffset + VaultFormat.kdfParamsLength,
        params.encode(),
      )
      ..setRange(
        VaultFormat.saltOffset,
        VaultFormat.saltOffset + VaultFormat.saltLength,
        salt,
      )
      ..[VaultFormat.aeadIdOffset] = VaultFormat.aeadIdXChaCha20Poly1305
      ..[VaultFormat.compressionIdOffsetV2] = compressionId
      ..setRange(
        VaultFormat.nonceOffsetV2,
        VaultFormat.nonceOffsetV2 + VaultFormat.nonceLength,
        nonce,
      );
    ByteData.sublistView(header)
      ..setUint16(VaultFormat.formatVerOffset, VaultFormat.formatVersionV2)
      ..setUint64(VaultFormat.ciphertextLenOffsetV2, ciphertextLen);
    return header;
  }
}
