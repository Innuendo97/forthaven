import 'package:meta/meta.dart';

@immutable
final class Tag {
  const Tag({required this.id, required this.name, required this.color});

  factory Tag.fromJson(Map<String, Object?> j) => Tag(
        id: j['id']! as String,
        name: j['name']! as String,
        color: j['color']! as String,
      );

  final String id;
  final String name;
  final String color; // "#RRGGBB"

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'color': color,
      };

  @override
  bool operator ==(Object other) =>
      other is Tag &&
      other.id == id &&
      other.name == name &&
      other.color == color;

  @override
  int get hashCode => Object.hash(id, name, color);
}
