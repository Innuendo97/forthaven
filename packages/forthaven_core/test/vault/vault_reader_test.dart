// ignore_for_file: lines_longer_than_80_chars

import 'dart:typed_data';

import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

void main() {
  group('VaultReader', () {
    test('rejects buffer shorter than minimum file', () async {
      expect(
        () => VaultReader().decode(
          bytes: Uint8List(VaultFormat.headerLengthV1 - 1),
          passphrase: SecureBytes.fromList('p'.codeUnits),
        ),
        throwsA(isA<InvalidVaultFormatException>()),
      );
    });

    test('rejects buffer with wrong MAGIC', () async {
      final bad =
          Uint8List(VaultFormat.headerLengthV2 + VaultFormat.tagLength);
      // Default 0-filled magic does not match "FORTHVEN".
      expect(
        () => VaultReader().decode(
          bytes: bad,
          passphrase: SecureBytes.fromList('p'.codeUnits),
        ),
        throwsA(isA<InvalidVaultFormatException>()),
      );
    });

    test('rejects unsupported FORMAT_VER', () async {
      final v = Vault.emptyAt(DateTime.utc(2026), vaultId: 'x');
      final pwd = SecureBytes.fromList('pp'.codeUnits);
      final bytes = await VaultWriter().encode(
        vault: v,
        passphrase: pwd,
        params: Argon2idParams.fast(),
      );
      // Patch FORMAT_VER to 99.
      ByteData.sublistView(bytes, VaultFormat.formatVerOffset).setUint16(0, 99);

      expect(
        () => VaultReader().decode(
          bytes: bytes,
          passphrase: SecureBytes.fromList(pwd.bytes),
        ),
        throwsA(isA<UnsupportedFormatVersionException>()),
      );
      pwd.dispose();
    });

    test('round-trip empty vault: encoded → decoded yields equal Vault',
        () async {
      final v = Vault.emptyAt(DateTime.utc(2026, 4, 24, 12), vaultId: 'vid');
      final pwd =
          SecureBytes.fromList('correct horse battery staple'.codeUnits);
      final bytes = await VaultWriter().encode(
        vault: v,
        passphrase: pwd,
        params: Argon2idParams.fast(),
      );
      final back = await VaultReader().decode(
        bytes: bytes,
        passphrase: SecureBytes.fromList(pwd.bytes),
      );
      expect(back, equals(v));
      pwd.dispose();
    });
  });
}
