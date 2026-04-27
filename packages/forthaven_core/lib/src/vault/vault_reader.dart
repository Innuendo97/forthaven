import 'dart:typed_data';

import 'package:cryptography/cryptography.dart' as c;
import 'package:forthaven_core/src/crypto/argon2id.dart';
import 'package:forthaven_core/src/crypto/hkdf.dart';
import 'package:forthaven_core/src/crypto/secure_bytes.dart';
import 'package:forthaven_core/src/crypto/xchacha20_poly1305.dart';
import 'package:forthaven_core/src/model/vault.dart';
import 'package:forthaven_core/src/vault/compression.dart';
import 'package:forthaven_core/src/vault/exceptions.dart';
import 'package:forthaven_core/src/vault/vault_codec.dart';
import 'package:forthaven_core/src/vault/vault_format.dart';

/// Decodes `.haven` bytes into a [Vault]. Accepts both v1 (legacy, no
/// compression byte, no compression) and v2 (compression byte, deflate
/// or none).
final class VaultReader {
  VaultReader();

  final Argon2id _argon = Argon2id();
  final XChaCha20Poly1305 _aead = XChaCha20Poly1305();

  Future<Vault> decode({
    required Uint8List bytes,
    required SecureBytes passphrase,
  }) async {
    if (bytes.length < VaultFormat.headerLengthV1 + VaultFormat.tagLength) {
      throw InvalidVaultFormatException(
        'buffer is shorter than minimum .haven file (${bytes.length} bytes)',
      );
    }

    for (var i = 0; i < VaultFormat.magicLength; i++) {
      if (bytes[VaultFormat.magicOffset + i] != VaultFormat.magic[i]) {
        throw InvalidVaultFormatException('MAGIC bytes mismatch');
      }
    }

    final view = ByteData.sublistView(bytes);
    final formatVer = view.getUint16(VaultFormat.formatVerOffset);
    switch (formatVer) {
      case VaultFormat.formatVersionV1:
        return _decryptAndParse(
          bytes: bytes,
          passphrase: passphrase,
          headerLength: VaultFormat.headerLengthV1,
          nonceOffset: VaultFormat.nonceOffsetV1,
          ciphertextLenOffset: VaultFormat.ciphertextLenOffsetV1,
          compressionId: VaultFormat.compressionIdNone,
        );
      case VaultFormat.formatVersionV2:
        if (bytes.length < VaultFormat.headerLengthV2 + VaultFormat.tagLength) {
          throw InvalidVaultFormatException(
            'v2 buffer shorter than minimum (${bytes.length} bytes)',
          );
        }
        final compressionId = bytes[VaultFormat.compressionIdOffsetV2];
        if (compressionId != VaultFormat.compressionIdNone &&
            compressionId != VaultFormat.compressionIdDeflate) {
          final hex = compressionId.toRadixString(16);
          throw InvalidVaultFormatException('unknown COMPRESSION_ID 0x$hex');
        }
        return _decryptAndParse(
          bytes: bytes,
          passphrase: passphrase,
          headerLength: VaultFormat.headerLengthV2,
          nonceOffset: VaultFormat.nonceOffsetV2,
          ciphertextLenOffset: VaultFormat.ciphertextLenOffsetV2,
          compressionId: compressionId,
        );
      default:
        throw UnsupportedFormatVersionException(formatVer);
    }
  }

  Future<Vault> _decryptAndParse({
    required Uint8List bytes,
    required SecureBytes passphrase,
    required int headerLength,
    required int nonceOffset,
    required int ciphertextLenOffset,
    required int compressionId,
  }) async {
    final view = ByteData.sublistView(bytes);

    if (bytes[VaultFormat.kdfIdOffset] != VaultFormat.kdfIdArgon2id) {
      final hex = bytes[VaultFormat.kdfIdOffset].toRadixString(16);
      throw InvalidVaultFormatException('unsupported KDF_ID 0x$hex');
    }
    if (bytes[VaultFormat.aeadIdOffset] !=
        VaultFormat.aeadIdXChaCha20Poly1305) {
      final hex = bytes[VaultFormat.aeadIdOffset].toRadixString(16);
      throw InvalidVaultFormatException('unsupported AEAD_ID 0x$hex');
    }

    final Argon2idParams params;
    try {
      params = Argon2idParams.decode(
        Uint8List.fromList(
          Uint8List.sublistView(
            bytes,
            VaultFormat.kdfParamsOffset,
            VaultFormat.kdfParamsOffset + VaultFormat.kdfParamsLength,
          ),
        ),
      );
      // ignore: avoid_catching_errors
    } on ArgumentError catch (e) {
      throw InvalidVaultFormatException('invalid KDF_PARAMS: ${e.message}');
    }
    final salt = Uint8List.fromList(
      Uint8List.sublistView(
        bytes,
        VaultFormat.saltOffset,
        VaultFormat.saltOffset + VaultFormat.saltLength,
      ),
    );
    final nonce = Uint8List.fromList(
      Uint8List.sublistView(
        bytes,
        nonceOffset,
        nonceOffset + VaultFormat.nonceLength,
      ),
    );
    final ctLen = view.getUint64(ciphertextLenOffset);
    final expectedTotal = headerLength + ctLen + VaultFormat.tagLength;
    if (bytes.length != expectedTotal) {
      throw InvalidVaultFormatException(
        'declared CIPHERTEXT_LEN ($ctLen) inconsistent with buffer length',
      );
    }

    final header = Uint8List.fromList(
      Uint8List.sublistView(bytes, 0, headerLength),
    );
    final ctWithTag = Uint8List.fromList(
      Uint8List.sublistView(bytes, headerLength),
    );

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
        final Uint8List plaintext;
        try {
          plaintext = await _aead.decrypt(
            key: dataKey,
            nonce: nonce,
            ciphertextWithTag: ctWithTag,
            aad: header,
          );
        } on c.SecretBoxAuthenticationError {
          throw WrongPassphraseException();
        }

        final Uint8List jsonBytes;
        if (compressionId == VaultFormat.compressionIdDeflate) {
          try {
            jsonBytes = Compression.deflateDecode(plaintext);
          } on FormatException catch (e) {
            throw InvalidVaultFormatException(
              'compressed payload could not be inflated: ${e.message}',
            );
          }
        } else {
          jsonBytes = plaintext;
        }

        final json = VaultCodec.decodeJson(jsonBytes);
        if (json is! Map) {
          throw InvalidVaultFormatException(
            'decrypted payload is not a JSON object',
          );
        }
        return Vault.fromJson(json.cast<String, Object?>());
      } finally {
        dataKey.dispose();
      }
    } finally {
      masterKey.dispose();
    }
  }
}
