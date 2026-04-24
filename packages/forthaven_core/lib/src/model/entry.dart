import 'package:forthaven_core/src/model/entry_kind.dart';
import 'package:meta/meta.dart';

@immutable
final class Entry {
  Entry({
    required this.id,
    required this.title,
    required this.kind,
    required List<String> tagIds,
    required this.createdAt,
    required this.updatedAt,
    required this.version,
    required Map<String, Object?> data,
  })  : tagIds = List<String>.unmodifiable(tagIds),
        data = Map<String, Object?>.unmodifiable(data);

  factory Entry.fromJson(Map<String, Object?> json) {
    return Entry(
      id: json['id']! as String,
      title: json['title']! as String,
      kind: EntryKind.fromWireName(json['kind']! as String),
      tagIds: (json['tag_ids']! as List).cast<String>(),
      createdAt: DateTime.parse(json['created_at']! as String),
      updatedAt: DateTime.parse(json['updated_at']! as String),
      version: json['version']! as int,
      data: Map<String, Object?>.from(json['data']! as Map),
    );
  }

  final String id;
  final String title;
  final EntryKind kind;
  final List<String> tagIds;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int version;
  final Map<String, Object?> data;

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'kind': kind.wireName,
        'tag_ids': tagIds,
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'version': version,
        'data': data,
      };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Entry &&
        other.id == id &&
        other.title == title &&
        other.kind == kind &&
        _listEq(other.tagIds, tagIds) &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt &&
        other.version == version &&
        _mapEq(other.data, data);
  }

  @override
  int get hashCode => Object.hash(
        id,
        title,
        kind,
        Object.hashAll(tagIds),
        createdAt,
        updatedAt,
        version,
        Object.hashAllUnordered(
          data.entries.map((e) => Object.hash(e.key, e.value)),
        ),
      );
}

bool _listEq<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Deep value-equality for [Map<String, Object?>] payloads.
///
/// Maps and lists are recursively compared by value; primitives and
/// strings fall back to `==`. This is needed because [Entry.data] is
/// reconstructed from JSON, where empty `<X>[]` and `<dynamic>[]` are
/// not `==` even though they hold the same values.
bool _mapEq(Map<String, Object?> a, Map<String, Object?> b) {
  if (a.length != b.length) return false;
  for (final key in a.keys) {
    if (!b.containsKey(key)) return false;
    if (!_deepEq(a[key], b[key])) return false;
  }
  return true;
}

bool _deepEq(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final k in a.keys) {
      if (!b.containsKey(k)) return false;
      if (!_deepEq(a[k], b[k])) return false;
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_deepEq(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}
