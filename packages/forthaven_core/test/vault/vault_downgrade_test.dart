import 'dart:typed_data';

import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

void main() {
  group('Downgrade / unsupported version', () {
    test('FORMAT_VER=0 is rejected', () async {
      final v = Vault.emptyAt(DateTime.utc(2026), vaultId: 'x');
      final pwd = SecureBytes.fromList('p'.codeUnits);
      final bytes = await VaultWriter().encode(
        vault: v,
        passphrase: pwd,
        params: Argon2idParams.fast(),
      );
      ByteData.sublistView(bytes, VaultFormat.formatVerOffset).setUint16(0, 0);
      expect(
        () => VaultReader().decode(
          bytes: bytes,
          passphrase: SecureBytes.fromList('p'.codeUnits),
        ),
        throwsA(isA<UnsupportedFormatVersionException>()),
      );
      pwd.dispose();
    });

    test('FORMAT_VER=999 is rejected', () async {
      final v = Vault.emptyAt(DateTime.utc(2026), vaultId: 'x');
      final pwd = SecureBytes.fromList('p'.codeUnits);
      final bytes = await VaultWriter().encode(
        vault: v,
        passphrase: pwd,
        params: Argon2idParams.fast(),
      );
      ByteData.sublistView(bytes, VaultFormat.formatVerOffset)
          .setUint16(0, 999);
      expect(
        () => VaultReader().decode(
          bytes: bytes,
          passphrase: SecureBytes.fromList('p'.codeUnits),
        ),
        throwsA(isA<UnsupportedFormatVersionException>()),
      );
      pwd.dispose();
    });
  });
}
