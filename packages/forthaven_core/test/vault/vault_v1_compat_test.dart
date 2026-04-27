// ignore_for_file: lines_longer_than_80_chars

import 'dart:io';
import 'dart:typed_data';

import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

import 'golden/regenerate.dart' show canonicalVault;

void main() {
  group('v1 backward compatibility', () {
    test('v1 golden file decodes correctly with the unified reader', () async {
      const packageRel = 'test/vault/golden/vault_v1_canonical.haven';
      const projectRel =
          'packages/forthaven_core/test/vault/golden/vault_v1_canonical.haven';
      final file =
          File(packageRel).existsSync() ? File(packageRel) : File(projectRel);
      final bytes = await file.readAsBytes();

      // Sanity-check: the fixture really is v1.
      expect(
        ByteData.sublistView(bytes, VaultFormat.formatVerOffset).getUint16(0),
        equals(VaultFormat.formatVersionV1),
      );
      expect(bytes.length, greaterThanOrEqualTo(VaultFormat.headerLengthV1));

      final back = await VaultReader().decode(
        bytes: bytes,
        passphrase: SecureBytes.fromList('canonical-passphrase'.codeUnits),
      );
      expect(back, equals(canonicalVault()));
    });
  });
}
