import 'package:forthaven_core/src/model/entry.dart';
import 'package:meta/meta.dart';

/// Records a single unresolved disagreement between two vaults during
/// merge: the two sides edited the same entry id at the same logical
/// version and the merger could not pick a deterministic winner.
@immutable
final class MergeConflict {
  const MergeConflict({
    required this.entryId,
    required this.local,
    required this.remote,
    required this.reason,
  });

  final String entryId;
  final Entry local;
  final Entry remote;

  /// Human-readable explanation of why this pair was flagged. Useful for
  /// UI surfacing in M7 (QR Bridge) and for test assertions.
  final String reason;

  @override
  bool operator ==(Object other) =>
      other is MergeConflict &&
      other.entryId == entryId &&
      other.local == local &&
      other.remote == remote &&
      other.reason == reason;

  @override
  int get hashCode => Object.hash(entryId, local, remote, reason);
}
