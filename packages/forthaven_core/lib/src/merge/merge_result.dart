import 'package:forthaven_core/src/merge/merge_conflict.dart';
import 'package:forthaven_core/src/model/vault.dart';
import 'package:meta/meta.dart';

@immutable
final class MergeResult {
  const MergeResult({
    required this.merged,
    required this.conflicts,
    required this.appliedFromRemote,
    required this.tombstonedFromRemote,
  });

  /// The merged vault, ready to write to disk.
  final Vault merged;

  /// Conflicts the merger could not auto-resolve. Empty when the
  /// merger ran with `forceLocal` or when no concurrent edits at the
  /// same `(updatedAt, version)` were observed.
  final List<MergeConflict> conflicts;

  /// Number of remote entries that were applied to the merged result
  /// (either added because absent locally, or replaced a stale local
  /// copy under LWW).
  final int appliedFromRemote;

  /// Number of remote tombstones that were applied (i.e. deleted an
  /// entry that was still present locally and not already tombstoned).
  final int tombstonedFromRemote;

  bool get hasConflicts => conflicts.isNotEmpty;
}
