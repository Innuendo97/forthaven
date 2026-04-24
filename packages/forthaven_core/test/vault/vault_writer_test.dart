import 'dart:typed_data';

import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

void main() {
  group('VaultWriter', () {
    test('produces a buffer with correct magic and FORMAT_VER=1', () async {
      final v = Vault.emptyAt(DateTime.utc(2026, 4, 24, 12), vaultId: 'vid');
      final pwd = SecureBytes.fromList('hunter2'.codeUnits);
      final out = await VaultWriter().encode(
        vault: v,
        passphrase: pwd,
        params: Argon2idParams.fast(),
      );

      expect(out.sublist(0, 8), equals(VaultFormat.magic));
      expect(
        ByteData.sublistView(out, VaultFormat.formatVerOffset).getUint16(0),
        equals(1),
      );
      expect(out[VaultFormat.kdfIdOffset], equals(VaultFormat.kdfIdArgon2id));
      expect(
        out[VaultFormat.aeadIdOffset],
        equals(VaultFormat.aeadIdXChaCha20Poly1305),
      );

      pwd.dispose();
    });

    test('output length is header + ciphertext_len + tag', () async {
      final v = Vault.emptyAt(DateTime.utc(2026, 4, 24, 12), vaultId: 'vid');
      final pwd = SecureBytes.fromList('p'.codeUnits);
      final out = await VaultWriter().encode(
        vault: v,
        passphrase: pwd,
        params: Argon2idParams.fast(),
      );

      final ctLen = ByteData.sublistView(out, VaultFormat.ciphertextLenOffset)
          .getUint64(0);
      expect(
        out.length,
        equals(VaultFormat.headerLength + ctLen + VaultFormat.tagLength),
      );

      pwd.dispose();
    });

    test('encoded KDF_PARAMS round-trip equals input', () async {
      final v = Vault.emptyAt(DateTime.utc(2026), vaultId: 'x');
      final pwd = SecureBytes.fromList('p'.codeUnits);
      final params = Argon2idParams.fast();
      final out = await VaultWriter().encode(
        vault: v,
        passphrase: pwd,
        params: params,
      );

      final paramBytes = Uint8List.sublistView(
        out,
        VaultFormat.kdfParamsOffset,
        VaultFormat.kdfParamsOffset + VaultFormat.kdfParamsLength,
      );
      final back = Argon2idParams.decode(Uint8List.fromList(paramBytes));
      expect(back.memoryKiB, equals(params.memoryKiB));
      expect(back.iterations, equals(params.iterations));
      expect(back.parallelism, equals(params.parallelism));

      pwd.dispose();
    });
  });
}
