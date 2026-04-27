// ignore_for_file: lines_longer_than_80_chars

import 'dart:typed_data';

import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

Future<Uint8List> _seal() async {
  final v = Vault.emptyAt(DateTime.utc(2026, 4, 24, 12), vaultId: 'vid');
  final pwd = SecureBytes.fromList('hunter2'.codeUnits);
  final out = await VaultWriter().encode(
    vault: v,
    passphrase: pwd,
    params: Argon2idParams.fast(),
  );
  pwd.dispose();
  return out;
}

void main() {
  group('Tamper detection', () {
    Future<void> expectTamperFails(int offset) async {
      final bytes = await _seal();
      bytes[offset] ^= 0x01;
      try {
        await VaultReader().decode(
          bytes: bytes,
          passphrase: SecureBytes.fromList('hunter2'.codeUnits),
        );
        fail('decoding tampered bytes did not throw (offset=$offset)');
      } on InvalidVaultFormatException {
        // ok
      } on UnsupportedFormatVersionException {
        // ok
      } on WrongPassphraseException {
        // ok — AAD or AEAD failure
      } catch (e) {
        fail('Unexpected exception type: ${e.runtimeType}');
      }
    }

    test('flipping any byte in MAGIC fails', () async {
      for (var i = 0; i < VaultFormat.magicLength; i++) {
        await expectTamperFails(VaultFormat.magicOffset + i);
      }
    });

    test('flipping FORMAT_VER bytes fails', () async {
      for (var i = 0; i < VaultFormat.formatVerLength; i++) {
        await expectTamperFails(VaultFormat.formatVerOffset + i);
      }
    });

    test('flipping a KDF_PARAMS byte fails', () async {
      await expectTamperFails(VaultFormat.kdfParamsOffset);
      await expectTamperFails(
        VaultFormat.kdfParamsOffset + VaultFormat.kdfParamsLength - 1,
      );
    });

    test('flipping a SALT byte fails', () async {
      await expectTamperFails(VaultFormat.saltOffset);
      await expectTamperFails(
        VaultFormat.saltOffset + VaultFormat.saltLength - 1,
      );
    });

    test('flipping a NONCE byte fails', () async {
      await expectTamperFails(VaultFormat.nonceOffsetV2);
      await expectTamperFails(
        VaultFormat.nonceOffsetV2 + VaultFormat.nonceLength - 1,
      );
    });

    test('flipping a CIPHERTEXT_LEN byte fails', () async {
      await expectTamperFails(VaultFormat.ciphertextLenOffsetV2);
    });

    test('flipping COMPRESSION_ID fails', () async {
      await expectTamperFails(VaultFormat.compressionIdOffsetV2);
    });

    test('flipping a ciphertext byte fails', () async {
      final bytes = await _seal();
      bytes[VaultFormat.headerLengthV2] ^= 0x01;
      expect(
        () => VaultReader().decode(
          bytes: bytes,
          passphrase: SecureBytes.fromList('hunter2'.codeUnits),
        ),
        throwsA(isA<WrongPassphraseException>()),
      );
    });

    test('flipping a TAG byte fails', () async {
      final bytes = await _seal();
      bytes[bytes.length - 1] ^= 0x01;
      expect(
        () => VaultReader().decode(
          bytes: bytes,
          passphrase: SecureBytes.fromList('hunter2'.codeUnits),
        ),
        throwsA(isA<WrongPassphraseException>()),
      );
    });
  });
}
