// Run with: dart run packages/forthaven_core/test/vault/golden/regenerate.dart
//
// Regenerates `vault_v2_canonical.haven` from the canonical fixture
// using a deterministic Random for salt and nonce. Commit the
// regenerated binary alongside any change to the fixture.
//
// `vault_v1_canonical.haven` is kept as a frozen historical fixture
// from M1: the current VaultWriter only emits v2, so v1 cannot be
// regenerated from this script. The v1 backward-compatibility test
// reads that file directly to verify the v2 reader still decodes v1.

import 'dart:io';
import 'dart:math';

import 'package:forthaven_core/forthaven_core.dart';

Future<void> main() async {
  final v = canonicalVault();
  final pwd = SecureBytes.fromList('canonical-passphrase'.codeUnits);
  final writer = VaultWriter(random: Random(42));
  final bytes = await writer.encode(
    vault: v,
    passphrase: pwd,
    params: Argon2idParams.fast(),
  );
  pwd.dispose();
  final out = File(
    'packages/forthaven_core/test/vault/golden/vault_v2_canonical.haven',
  );
  await out.writeAsBytes(bytes, flush: true);
  // ignore: avoid_print
  print('wrote ${bytes.length} bytes to ${out.path}');
}

Vault canonicalVault() => Vault(
      schemaVersion: 1,
      vaultId: 'canonical',
      createdAt: DateTime.utc(2026, 4, 24, 12),
      updatedAt: DateTime.utc(2026, 4, 24, 13),
      entries: [
        Entry(
          id: 'e1',
          title: 'GitHub',
          kind: EntryKind.password,
          tagIds: const ['t_dev'],
          createdAt: DateTime.utc(2026, 4, 24, 12),
          updatedAt: DateTime.utc(2026, 4, 24, 12),
          version: 1,
          data: const {
            'username': 'alice',
            'password': 'p4ssw0rd',
            'url': 'https://github.com',
          },
        ),
      ],
      tags: const [Tag(id: 't_dev', name: 'dev', color: '#8AB4FF')],
      relations: const [],
      deletedTombstones: const [],
      settings: Settings.defaults,
    );
