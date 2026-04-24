import 'package:forthaven_core/src/model/entry.dart';
import 'package:forthaven_core/src/model/relation.dart';
import 'package:forthaven_core/src/model/settings.dart';
import 'package:forthaven_core/src/model/tag.dart';
import 'package:forthaven_core/src/model/tombstone.dart';
import 'package:meta/meta.dart';

@immutable
final class Vault {
  Vault({
    required this.schemaVersion,
    required this.vaultId,
    required this.createdAt,
    required this.updatedAt,
    required List<Entry> entries,
    required List<Tag> tags,
    required List<Relation> relations,
    required List<Tombstone> deletedTombstones,
    required this.settings,
  })  : entries = List<Entry>.unmodifiable(entries),
        tags = List<Tag>.unmodifiable(tags),
        relations = List<Relation>.unmodifiable(relations),
        deletedTombstones = List<Tombstone>.unmodifiable(deletedTombstones);

  factory Vault.emptyAt(DateTime now, {required String vaultId}) => Vault(
        schemaVersion: 1,
        vaultId: vaultId,
        createdAt: now,
        updatedAt: now,
        entries: const [],
        tags: const [],
        relations: const [],
        deletedTombstones: const [],
        settings: Settings.defaults,
      );

  factory Vault.fromJson(Map<String, Object?> j) => Vault(
        schemaVersion: j['schema_version']! as int,
        vaultId: j['vault_id']! as String,
        createdAt: DateTime.parse(j['created_at']! as String),
        updatedAt: DateTime.parse(j['updated_at']! as String),
        entries: [
          for (final e in j['entries']! as List)
            Entry.fromJson((e as Map).cast<String, Object?>()),
        ],
        tags: [
          for (final t in j['tags']! as List)
            Tag.fromJson((t as Map).cast<String, Object?>()),
        ],
        relations: [
          for (final r in j['relations']! as List)
            Relation.fromJson((r as Map).cast<String, Object?>()),
        ],
        deletedTombstones: [
          for (final t in j['deleted_tombstones']! as List)
            Tombstone.fromJson((t as Map).cast<String, Object?>()),
        ],
        settings: Settings.fromJson(
          (j['settings']! as Map).cast<String, Object?>(),
        ),
      );

  final int schemaVersion;
  final String vaultId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<Entry> entries;
  final List<Tag> tags;
  final List<Relation> relations;
  final List<Tombstone> deletedTombstones;
  final Settings settings;

  Map<String, Object?> toJson() => {
        'created_at': createdAt.toUtc().toIso8601String(),
        'deleted_tombstones': [for (final t in deletedTombstones) t.toJson()],
        'entries': [for (final e in entries) e.toJson()],
        'relations': [for (final r in relations) r.toJson()],
        'schema_version': schemaVersion,
        'settings': settings.toJson(),
        'tags': [for (final t in tags) t.toJson()],
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'vault_id': vaultId,
      };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Vault &&
        other.schemaVersion == schemaVersion &&
        other.vaultId == vaultId &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt &&
        _listEq(other.entries, entries) &&
        _listEq(other.tags, tags) &&
        _listEq(other.relations, relations) &&
        _listEq(other.deletedTombstones, deletedTombstones) &&
        other.settings == settings;
  }

  @override
  int get hashCode => Object.hash(
        schemaVersion,
        vaultId,
        createdAt,
        updatedAt,
        Object.hashAll(entries),
        Object.hashAll(tags),
        Object.hashAll(relations),
        Object.hashAll(deletedTombstones),
        settings,
      );
}

bool _listEq<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
