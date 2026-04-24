import 'package:meta/meta.dart';

enum RelationKind {
  linked('linked'),
  derived('derived'),
  alias('alias');

  const RelationKind(this.wireName);
  final String wireName;

  static RelationKind fromWireName(String name) {
    for (final v in RelationKind.values) {
      if (v.wireName == name) return v;
    }
    throw ArgumentError.value(name, 'name', 'unknown RelationKind');
  }
}

@immutable
final class Relation {
  const Relation({required this.from, required this.to, required this.kind});

  factory Relation.fromJson(Map<String, Object?> j) => Relation(
        from: j['from']! as String,
        to: j['to']! as String,
        kind: RelationKind.fromWireName(j['kind']! as String),
      );

  final String from;
  final String to;
  final RelationKind kind;

  Map<String, Object?> toJson() => {
        'from': from,
        'to': to,
        'kind': kind.wireName,
      };

  @override
  bool operator ==(Object other) =>
      other is Relation &&
      other.from == from &&
      other.to == to &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(from, to, kind);
}
