import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

void main() {
  group('Vault', () {
    test('toJson / fromJson round-trip preserves all sections', () {
      final v = Vault(
        schemaVersion: 1,
        vaultId: '01HXYZ',
        createdAt: DateTime.utc(2026, 4, 24, 12),
        updatedAt: DateTime.utc(2026, 4, 24, 13),
        entries: [
          Entry(
            id: 'e1',
            title: 'mail',
            kind: EntryKind.password,
            tagIds: const [],
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
            version: 1,
            data: const {'password': 'pw'},
          ),
        ],
        tags: const [Tag(id: 't1', name: 'work', color: '#8AB4FF')],
        relations: const [
          Relation(from: 'e1', to: 'e1', kind: RelationKind.alias),
        ],
        deletedTombstones: [
          Tombstone(id: 'e0', deletedAt: DateTime.utc(2026)),
        ],
        settings: const Settings(
          autoLockSeconds: 600,
          clipboardClearSeconds: 30,
          defaultPasswordPolicy: PasswordPolicy(
            length: 24,
            symbols: false,
            ambiguous: true,
          ),
        ),
      );

      final back = Vault.fromJson(v.toJson());
      expect(back, equals(v));
    });

    test('empty vault round-trips', () {
      final v = Vault.emptyAt(DateTime.utc(2026, 4, 24, 12), vaultId: 'vid');
      final back = Vault.fromJson(v.toJson());
      expect(back, equals(v));
      expect(back.entries, isEmpty);
      expect(back.tags, isEmpty);
      expect(back.relations, isEmpty);
      expect(back.deletedTombstones, isEmpty);
    });
  });
}
