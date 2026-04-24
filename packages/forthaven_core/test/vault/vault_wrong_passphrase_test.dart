// ignore_for_file: lines_longer_than_80_chars

import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

void main() {
  group('Wrong passphrase', () {
    test('throws WrongPassphraseException with no info-leaking message',
        () async {
      final v = Vault.emptyAt(DateTime.utc(2026), vaultId: 'x');
      final pwd = SecureBytes.fromList('correct'.codeUnits);
      final bytes = await VaultWriter().encode(
        vault: v,
        passphrase: pwd,
        params: Argon2idParams.fast(),
      );
      pwd.dispose();

      try {
        await VaultReader().decode(
          bytes: bytes,
          passphrase: SecureBytes.fromList('wrong'.codeUnits),
        );
        fail('expected WrongPassphraseException');
      } on WrongPassphraseException catch (e) {
        final s = e.toString();
        expect(
          s.contains('correct'),
          isFalse,
          reason: 'message must not echo correct passphrase',
        );
        expect(
          s.contains('wrong'),
          isFalse,
          reason: 'message must not echo provided passphrase',
        );
        expect(
          s.contains('key'),
          isFalse,
          reason: 'message must not mention internal key material',
        );
      }
    });
  });
}
