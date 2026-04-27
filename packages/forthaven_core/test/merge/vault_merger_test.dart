// ignore_for_file: lines_longer_than_80_chars

import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

Entry _entry(
  String id, {
  required DateTime updatedAt,
  int version = 1,
  Map<String, Object?> data = const {'username': 'u', 'password': 'p'},
  String title = 't',
}) =>
    Entry(
      id: id,
      title: title,
      kind: EntryKind.password,
      tagIds: const [],
      createdAt: DateTime.utc(2026),
      updatedAt: updatedAt,
      version: version,
      data: data,
    );

Vault _vault({
  required List<Entry> entries,
  List<Tombstone> tombstones = const [],
  String vaultId = 'v',
}) =>
    Vault(
      schemaVersion: 1,
      vaultId: vaultId,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
      entries: entries,
      tags: const [],
      relations: const [],
      deletedTombstones: tombstones,
      settings: Settings.defaults,
    );

void main() {
  final mergeAt = DateTime.utc(2026, 6);
  final merger = VaultMerger(now: mergeAt);

  group('VaultMerger', () {
    test('merging identical vaults yields no conflicts and no changes', () {
      final e = _entry('a', updatedAt: DateTime.utc(2026, 2));
      final local = _vault(entries: [e]);
      final remote = _vault(entries: [e]);

      final r = merger.merge(local: local, remote: remote);

      expect(r.conflicts, isEmpty);
      expect(r.appliedFromRemote, equals(0));
      expect(r.tombstonedFromRemote, equals(0));
      expect(r.merged.entries, equals([e]));
      expect(r.merged.deletedTombstones, isEmpty);
      expect(r.merged.updatedAt, equals(mergeAt));
    });

    test('remote entry not present locally is applied', () {
      final a = _entry('a', updatedAt: DateTime.utc(2026, 2));
      final b = _entry('b', updatedAt: DateTime.utc(2026, 3));
      final local = _vault(entries: [a]);
      final remote = _vault(entries: [a, b]);

      final r = merger.merge(local: local, remote: remote);

      expect(r.conflicts, isEmpty);
      expect(r.appliedFromRemote, equals(1));
      expect(r.merged.entries.map((e) => e.id), equals(['a', 'b']));
    });

    test('newer remote (later updatedAt) overwrites local', () {
      final localA = _entry('a', updatedAt: DateTime.utc(2026, 2));
      final remoteA = _entry(
        'a',
        updatedAt: DateTime.utc(2026, 3),
        data: const {'username': 'u', 'password': 'new'},
      );
      final local = _vault(entries: [localA]);
      final remote = _vault(entries: [remoteA]);

      final r = merger.merge(local: local, remote: remote);

      expect(r.conflicts, isEmpty);
      expect(r.appliedFromRemote, equals(1));
      expect(r.merged.entries.single, equals(remoteA));
    });

    test('newer remote (same updatedAt, higher version) overwrites local', () {
      final t = DateTime.utc(2026, 2);
      final localA = _entry('a', updatedAt: t);
      final remoteA = _entry(
        'a',
        updatedAt: t,
        version: 2,
        data: const {'username': 'u', 'password': 'newer'},
      );
      final local = _vault(entries: [localA]);
      final remote = _vault(entries: [remoteA]);

      final r = merger.merge(local: local, remote: remote);

      expect(r.conflicts, isEmpty);
      expect(r.appliedFromRemote, equals(1));
      expect(r.merged.entries.single, equals(remoteA));
    });

    test('older remote (earlier updatedAt) does not overwrite local', () {
      final localA = _entry('a', updatedAt: DateTime.utc(2026, 3));
      final remoteA = _entry('a', updatedAt: DateTime.utc(2026, 2));
      final local = _vault(entries: [localA]);
      final remote = _vault(entries: [remoteA]);

      final r = merger.merge(local: local, remote: remote);

      expect(r.conflicts, isEmpty);
      expect(r.appliedFromRemote, equals(0));
      expect(r.merged.entries.single, equals(localA));
    });

    test(
      'concurrent edit at same (updatedAt, version) records a conflict and keeps local under preferLocal',
      () {
        final t = DateTime.utc(2026, 2);
        final localA = _entry(
          'a',
          updatedAt: t,
          data: const {'username': 'u', 'password': 'L'},
        );
        final remoteA = _entry(
          'a',
          updatedAt: t,
          data: const {'username': 'u', 'password': 'R'},
        );
        final local = _vault(entries: [localA]);
        final remote = _vault(entries: [remoteA]);

        final r = merger.merge(local: local, remote: remote);

        expect(r.conflicts, hasLength(1));
        expect(r.conflicts.single.entryId, equals('a'));
        expect(r.conflicts.single.local, equals(localA));
        expect(r.conflicts.single.remote, equals(remoteA));
        expect(r.appliedFromRemote, equals(0));
        expect(r.merged.entries.single, equals(localA));
      },
    );

    test('preferRemote strategy overwrites and still records the conflict',
        () {
      final t = DateTime.utc(2026, 2);
      final localA = _entry(
        'a',
        updatedAt: t,
        data: const {'username': 'u', 'password': 'L'},
      );
      final remoteA = _entry(
        'a',
        updatedAt: t,
        data: const {'username': 'u', 'password': 'R'},
      );
      final r = const VaultMerger(strategy: MergeStrategy.preferRemote).merge(
        local: _vault(entries: [localA]),
        remote: _vault(entries: [remoteA]),
      );

      expect(r.conflicts, hasLength(1));
      expect(r.appliedFromRemote, equals(1));
      expect(r.merged.entries.single, equals(remoteA));
    });

    test('forceLocal strategy keeps local and records no conflicts', () {
      final t = DateTime.utc(2026, 2);
      final localA = _entry(
        'a',
        updatedAt: t,
        data: const {'username': 'u', 'password': 'L'},
      );
      final remoteA = _entry(
        'a',
        updatedAt: t,
        data: const {'username': 'u', 'password': 'R'},
      );
      final r = const VaultMerger(strategy: MergeStrategy.forceLocal).merge(
        local: _vault(entries: [localA]),
        remote: _vault(entries: [remoteA]),
      );

      expect(r.conflicts, isEmpty);
      expect(r.merged.entries.single, equals(localA));
    });

    test('remote tombstone deletes a still-present local entry', () {
      final localA = _entry('a', updatedAt: DateTime.utc(2026, 2));
      final localB = _entry('b', updatedAt: DateTime.utc(2026, 2));
      final remoteTomb = Tombstone(
        id: 'a',
        deletedAt: DateTime.utc(2026, 4),
      );

      final r = merger.merge(
        local: _vault(entries: [localA, localB]),
        remote: _vault(entries: const [], tombstones: [remoteTomb]),
      );

      expect(r.tombstonedFromRemote, equals(1));
      expect(r.merged.entries.map((e) => e.id), equals(['b']));
      expect(r.merged.deletedTombstones, contains(remoteTomb));
    });

    test('local tombstone drops a remote entry on the same id', () {
      final remoteA = _entry('a', updatedAt: DateTime.utc(2026, 2));
      final remoteB = _entry('b', updatedAt: DateTime.utc(2026, 2));
      final localTomb = Tombstone(
        id: 'a',
        deletedAt: DateTime.utc(2026, 4),
      );

      final r = merger.merge(
        local: _vault(entries: const [], tombstones: [localTomb]),
        remote: _vault(entries: [remoteA, remoteB]),
      );

      // remote entry "a" must NOT survive the merge.
      expect(r.merged.entries.map((e) => e.id), equals(['b']));
      expect(r.merged.deletedTombstones, contains(localTomb));
      // We did not import any new tombstone from remote.
      expect(r.tombstonedFromRemote, equals(0));
    });

    test('newer-remote tombstone supersedes older-local tombstone', () {
      final localTomb = Tombstone(id: 'a', deletedAt: DateTime.utc(2026, 2));
      final remoteTomb = Tombstone(id: 'a', deletedAt: DateTime.utc(2026, 5));

      final r = merger.merge(
        local: _vault(entries: const [], tombstones: [localTomb]),
        remote: _vault(entries: const [], tombstones: [remoteTomb]),
      );

      expect(r.merged.deletedTombstones, equals([remoteTomb]));
    });

    test('older-remote tombstone does not overwrite a newer local one', () {
      final localTomb = Tombstone(id: 'a', deletedAt: DateTime.utc(2026, 5));
      final remoteTomb = Tombstone(id: 'a', deletedAt: DateTime.utc(2026, 2));

      final r = merger.merge(
        local: _vault(entries: const [], tombstones: [localTomb]),
        remote: _vault(entries: const [], tombstones: [remoteTomb]),
      );

      expect(r.merged.deletedTombstones, equals([localTomb]));
    });

    test(
      'remote tombstone present locally too is not double-counted in tombstonedFromRemote',
      () {
        final t = Tombstone(id: 'a', deletedAt: DateTime.utc(2026, 2));
        final r = merger.merge(
          local: _vault(entries: const [], tombstones: [t]),
          remote: _vault(entries: const [], tombstones: [t]),
        );
        expect(r.tombstonedFromRemote, equals(0));
        expect(r.merged.deletedTombstones, equals([t]));
      },
    );

    test('hasConflicts reflects the conflicts list', () {
      final t = DateTime.utc(2026, 2);
      final localA = _entry('a', updatedAt: t, data: const {'p': 'L'});
      final remoteA = _entry('a', updatedAt: t, data: const {'p': 'R'});
      final r = merger.merge(
        local: _vault(entries: [localA]),
        remote: _vault(entries: [remoteA]),
      );
      expect(r.hasConflicts, isTrue);

      final clean = merger.merge(
        local: _vault(entries: const []),
        remote: _vault(entries: const []),
      );
      expect(clean.hasConflicts, isFalse);
    });
  });

  group('MergeConflict equality', () {
    test('two conflicts with identical fields are equal', () {
      final a = _entry('x', updatedAt: DateTime.utc(2026, 2));
      final b = _entry(
        'x',
        updatedAt: DateTime.utc(2026, 2),
        data: const {'username': 'u', 'password': 'q'},
      );
      final c1 = MergeConflict(entryId: 'x', local: a, remote: b, reason: 'r');
      final c2 = MergeConflict(entryId: 'x', local: a, remote: b, reason: 'r');
      expect(c1, equals(c2));
      expect(c1.hashCode, equals(c2.hashCode));
    });
  });
}
