import 'package:forthaven_core/src/merge/merge_conflict.dart';
import 'package:forthaven_core/src/merge/merge_result.dart';
import 'package:forthaven_core/src/model/entry.dart';
import 'package:forthaven_core/src/model/tombstone.dart';
import 'package:forthaven_core/src/model/vault.dart';

/// Strategy for resolving entries that exist on both sides at the same
/// logical version (`updatedAt` *and* `version`) but with different
/// content. Used by [VaultMerger.merge].
enum MergeStrategy {
  /// Keep the local entry; record a [MergeConflict] for the UI.
  preferLocal,

  /// Keep the remote entry; record a [MergeConflict] for the UI.
  preferRemote,

  /// Keep the local entry silently — no [MergeConflict] is recorded.
  forceLocal,
}

/// Merges two [Vault]s using last-write-wins on `(updatedAt, version)`
/// plus tombstone-wins for deletions. Designed for the QR Bridge flow
/// in M7 but usable standalone.
///
/// Limitations (deliberate for M2):
/// - A tombstone for id X always drops entry X, even if X was
///   re-created locally after the tombstone was authored. Re-creation
///   after delete must reuse a new id.
/// - Tags, relations and settings are taken from `local` unchanged.
///   M5 will extend the merger when import/export needs them.
final class VaultMerger {
  const VaultMerger({
    this.strategy = MergeStrategy.preferLocal,
    this.now,
  });

  final MergeStrategy strategy;

  /// Override clock for deterministic tests. Defaults to
  /// `DateTime.now().toUtc()` at merge time.
  final DateTime? now;

  MergeResult merge({required Vault local, required Vault remote}) {
    final tombstoneIds = _mergeTombstones(local, remote);
    final entryById = <String, Entry>{
      for (final e in local.entries) e.id: e,
    };

    final conflicts = <MergeConflict>[];
    var applied = 0;

    for (final r in remote.entries) {
      if (tombstoneIds.containsKey(r.id)) {
        entryById.remove(r.id);
        continue;
      }
      final localEntry = entryById[r.id];
      if (localEntry == null) {
        entryById[r.id] = r;
        applied += 1;
        continue;
      }

      final cmp = _compare(localEntry, r);
      if (cmp < 0) {
        // remote is newer
        entryById[r.id] = r;
        applied += 1;
      } else if (cmp > 0) {
        // local is newer; keep it
      } else {
        // same (updatedAt, version) — content may still differ
        if (r != localEntry) {
          if (strategy == MergeStrategy.preferRemote) {
            entryById[r.id] = r;
            applied += 1;
          }
          if (strategy != MergeStrategy.forceLocal) {
            conflicts.add(
              MergeConflict(
                entryId: r.id,
                local: localEntry,
                remote: r,
                reason: 'concurrent edit at same updatedAt+version',
              ),
            );
          }
        }
      }
    }

    // Apply local tombstones too — they may delete entries that only
    // exist locally (we already populated entryById from local entries
    // above, so any local tombstone needs to drop them).
    for (final id in tombstoneIds.keys) {
      entryById.remove(id);
    }

    var tombstoned = 0;
    for (final t in remote.deletedTombstones) {
      final localHasIt = local.deletedTombstones.any((lt) => lt.id == t.id);
      if (!localHasIt) {
        tombstoned += 1;
      }
    }

    final mergedEntries = entryById.values.toList(growable: false)
      ..sort((a, b) => a.id.compareTo(b.id));
    final mergedTombstones = [
      for (final entry in tombstoneIds.entries)
        Tombstone(id: entry.key, deletedAt: entry.value),
    ]..sort((a, b) => a.id.compareTo(b.id));

    return MergeResult(
      merged: Vault(
        schemaVersion: local.schemaVersion,
        vaultId: local.vaultId,
        createdAt: local.createdAt,
        updatedAt: now ?? DateTime.now().toUtc(),
        entries: mergedEntries,
        tags: local.tags,
        relations: local.relations,
        deletedTombstones: mergedTombstones,
        settings: local.settings,
      ),
      conflicts: conflicts,
      appliedFromRemote: applied,
      tombstonedFromRemote: tombstoned,
    );
  }

  Map<String, DateTime> _mergeTombstones(Vault local, Vault remote) {
    final out = <String, DateTime>{};
    for (final t in local.deletedTombstones) {
      out[t.id] = t.deletedAt;
    }
    for (final t in remote.deletedTombstones) {
      final existing = out[t.id];
      if (existing == null || t.deletedAt.isAfter(existing)) {
        out[t.id] = t.deletedAt;
      }
    }
    return out;
  }

  int _compare(Entry a, Entry b) {
    final t = a.updatedAt.compareTo(b.updatedAt);
    if (t != 0) return t;
    return a.version.compareTo(b.version);
  }
}
