// ignore_for_file: lines_longer_than_80_chars

import 'dart:io';

import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

import 'golden/regenerate.dart' show canonicalVault;

Vault _vaultWith(List<Entry> entries) => Vault(
      schemaVersion: 1,
      vaultId: 'vid',
      createdAt: DateTime.utc(2026, 4, 24, 12),
      updatedAt: DateTime.utc(2026, 4, 24, 13),
      entries: entries,
      tags: const [],
      relations: const [],
      deletedTombstones: const [],
      settings: Settings.defaults,
    );

Entry _entry(
  String id,
  EntryKind kind,
  Map<String, Object?> data, {
  String title = 'item',
}) =>
    Entry(
      id: id,
      title: title,
      kind: kind,
      tagIds: const [],
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
      version: 1,
      data: data,
    );

void main() {
  group('Vault round-trip via .haven', () {
    Future<void> roundtrip(Vault v, {String pwd = 'hunter2'}) async {
      final passphrase = SecureBytes.fromList(pwd.codeUnits);
      final bytes = await VaultWriter().encode(
        vault: v,
        passphrase: passphrase,
        params: Argon2idParams.fast(),
      );
      final back = await VaultReader().decode(
        bytes: bytes,
        passphrase: SecureBytes.fromList(pwd.codeUnits),
      );
      expect(back, equals(v));
      passphrase.dispose();
    }

    test('empty vault', () async {
      await roundtrip(_vaultWith(const []));
    });

    test('one entry of every EntryKind', () async {
      final entries = <Entry>[
        _entry(
          '1',
          EntryKind.password,
          const {'username': 'u', 'password': 'p'},
        ),
        _entry('2', EntryKind.secureNote, const {'content': '# note'}),
        _entry('3', EntryKind.identity, const {
          'full_name': 'A B',
          'phones': <String>[],
          'emails': <String>[],
          'addresses': <Map<String, String>>[],
        }),
        _entry('4', EntryKind.card, const {
          'holder': 'A',
          'number': '4111',
          'expiry': '12/30',
          'cvv': '000',
        }),
        _entry('5', EntryKind.sshKey, const {
          'algorithm': 'ed25519',
          'private_key_pem': '---',
          'public_key': 'ssh-ed25519 AAA',
          'hosts': <String>[],
        }),
        _entry('6', EntryKind.totp, const {
          'issuer': 'X',
          'account': 'a',
          'secret_base32': 'JBSW',
          'digits': 6,
          'period': 30,
          'algorithm': 'SHA1',
        }),
        _entry('7', EntryKind.fileBlob, const {
          'filename': 'a.txt',
          'mime': 'text/plain',
          'bytes_b64': '',
          'sha256': '',
        }),
        _entry(
          '8',
          EntryKind.custom,
          const {'fields': <Map<String, Object?>>[]},
        ),
      ];
      await roundtrip(_vaultWith(entries));
    });

    test('100 entries', () async {
      final entries = [
        for (var i = 0; i < 100; i++)
          _entry(
            'e$i',
            EntryKind.password,
            {'username': 'u$i', 'password': 'p$i'},
            title: 'item $i',
          ),
      ];
      await roundtrip(_vaultWith(entries));
    });

    test('unicode and emoji titles', () async {
      final entries = [
        _entry(
          'u1',
          EntryKind.secureNote,
          const {'content': 'caffè ☕'},
          title: '📓 Diario',
        ),
        _entry(
          'u2',
          EntryKind.secureNote,
          const {'content': '日本語'},
          title: 'メモ',
        ),
      ];
      await roundtrip(_vaultWith(entries));
    });
  });

  group('Golden file', () {
    test('vault_v1_canonical.haven decodes to the canonical Vault', () async {
      // dart test sets cwd to the package root; resolve from there
      // first, fall back to the project-root path used by some
      // workspace runners.
      const packageRel = 'test/vault/golden/vault_v1_canonical.haven';
      const projectRel =
          'packages/forthaven_core/test/vault/golden/vault_v1_canonical.haven';
      final file = File(packageRel).existsSync()
          ? File(packageRel)
          : File(projectRel);
      final bytes = await file.readAsBytes();
      final back = await VaultReader().decode(
        bytes: bytes,
        passphrase: SecureBytes.fromList('canonical-passphrase'.codeUnits),
      );
      final expected = canonicalVault();
      expect(back, equals(expected));
    });
  });
}
