import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

void main() {
  group('Entry', () {
    test('toJson / fromJson round-trip preserves all fields', () {
      final e = Entry(
        id: 'e_001',
        title: 'GitHub',
        kind: EntryKind.password,
        tagIds: const ['t_dev', 't_oss'],
        createdAt: DateTime.utc(2026, 4, 24, 12),
        updatedAt: DateTime.utc(2026, 4, 24, 13),
        version: 2,
        data: const {
          'username': 'alice',
          'password': 's3cr3t',
          'url': 'https://github.com',
        },
      );

      final json = e.toJson();
      final back = Entry.fromJson(json);

      expect(back.id, equals(e.id));
      expect(back.title, equals(e.title));
      expect(back.kind, equals(e.kind));
      expect(back.tagIds, equals(e.tagIds));
      expect(back.createdAt, equals(e.createdAt));
      expect(back.updatedAt, equals(e.updatedAt));
      expect(back.version, equals(e.version));
      expect(back.data, equals(e.data));
    });

    test('Entry equality is value-based', () {
      final a = Entry(
        id: 'x',
        title: 't',
        kind: EntryKind.secureNote,
        tagIds: const [],
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
        version: 1,
        data: const {'content': 'hi'},
      );
      final b = Entry(
        id: 'x',
        title: 't',
        kind: EntryKind.secureNote,
        tagIds: const [],
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
        version: 1,
        data: const {'content': 'hi'},
      );
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
    });

    test('EntryKind serializes to its snake_case name', () {
      expect(EntryKind.password.wireName, 'password');
      expect(EntryKind.secureNote.wireName, 'secure_note');
      expect(EntryKind.sshKey.wireName, 'ssh_key');
      expect(EntryKind.fileBlob.wireName, 'file_blob');
      expect(EntryKind.fromWireName('totp'), EntryKind.totp);
      expect(
        () => EntryKind.fromWireName('nope'),
        throwsArgumentError,
      );
    });
  });
}
