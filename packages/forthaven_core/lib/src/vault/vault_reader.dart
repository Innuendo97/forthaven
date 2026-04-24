import 'dart:typed_data';

import 'package:cryptography/cryptography.dart' as c;
import 'package:forthaven_core/src/crypto/argon2id.dart';
import 'package:forthaven_core/src/crypto/hkdf.dart';
import 'package:forthaven_core/src/crypto/secure_bytes.dart';
import 'package:forthaven_core/src/crypto/xchacha20_poly1305.dart';
import 'package:forthaven_core/src/model/vault.dart';
import 'package:forthaven_core/src/vault/exceptions.dart';
import 'package:forthaven_core/src/vault/vault_codec.dart';
import 'package:forthaven_core/src/vault/vault_format.dart';

final class VaultReader {
  VaultReader();

  final Argon2id _argon = Argon2id();
  final XChaCha20Poly1305 _aead = XChaCha20Poly1305();

  Future<Vault> decode({
    required Uint8List bytes,
    required SecureBytes passphrase,
  }) async {
    if (bytes.length < VaultFormat.headerLength + VaultFormat.tagLength) {
      throw InvalidVaultFormatException(
        'buffer is shorter than minimum .haven file (${bytes.length} bytes)',
      );
    }

    // MAGIC.
    for (var i = 0; i < VaultFormat.magicLength; i++) {
      if (bytes[VaultFormat.magicOffset + i] != VaultFormat.magic[i]) {
        throw InvalidVaultFormatException('MAGIC bytes mismatch');
      }
    }

    final view = ByteData.sublistView(bytes);
    final formatVer = view.getUint16(VaultFormat.formatVerOffset);
    if (formatVer != VaultFormat.formatVersion) {
      throw UnsupportedFormatVersionException(formatVer);
    }

    if (bytes[VaultFormat.kdfIdOffset] != VaultFormat.kdfIdArgon2id) {
      final hex = bytes[VaultFormat.kdfIdOffset].toRadixString(16);
      throw InvalidVaultFormatException('unsupported KDF_ID 0x$hex');
    }
    if (bytes[VaultFormat.aeadIdOffset] !=
        VaultFormat.aeadIdXChaCha20Poly1305) {
      final hex = bytes[VaultFormat.aeadIdOffset].toRadixString(16);
      throw InvalidVaultFormatException('unsupported AEAD_ID 0x$hex');
    }

    // Defensive: KDF_PARAMS bounds violations from a tampered or
    // corrupted header surface as ArgumentError. Convert them to a
    // domain exception so callers see consistent failure modes.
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
        VaultFormat.nonceOffset,
        VaultFormat.nonceOffset + VaultFormat.nonceLength,
      ),
    );
    final ctLen = view.getUint64(VaultFormat.ciphertextLenOffset);
    final expectedTotal =
        VaultFormat.headerLength + ctLen + VaultFormat.tagLength;
    if (bytes.length != expectedTotal) {
      throw InvalidVaultFormatException(
        'declared CIPHERTEXT_LEN ($ctLen) inconsistent with buffer length',
      );
    }

    final header = Uint8List.fromList(
      Uint8List.sublistView(bytes, 0, VaultFormat.headerLength),
    );
    final ctWithTag = Uint8List.fromList(
      Uint8List.sublistView(bytes, VaultFormat.headerLength),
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

        final json = VaultCodec.decodeJson(plaintext);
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
