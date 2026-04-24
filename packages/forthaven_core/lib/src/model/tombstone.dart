import 'package:meta/meta.dart';

@immutable
final class Tombstone {
  const Tombstone({required this.id, required this.deletedAt});

  factory Tombstone.fromJson(Map<String, Object?> j) => Tombstone(
        id: j['id']! as String,
        deletedAt: DateTime.parse(j['deleted_at']! as String),
      );

  final String id;
  final DateTime deletedAt;

  Map<String, Object?> toJson() => {
        'id': id,
        'deleted_at': deletedAt.toUtc().toIso8601String(),
      };

  @override
  bool operator ==(Object other) =>
      other is Tombstone && other.id == id && other.deletedAt == deletedAt;

  @override
  int get hashCode => Object.hash(id, deletedAt);
}
