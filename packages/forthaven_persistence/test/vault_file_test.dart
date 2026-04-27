import 'dart:io';
import 'dart:typed_data';

import 'package:forthaven_persistence/forthaven_persistence.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  group('VaultFile', () {
    late Directory tmp;

    setUp(() {
      tmp = Directory.systemTemp.createTempSync('forthaven_vfile_');
    });

    tearDown(() {
      if (tmp.existsSync()) {
        tmp.deleteSync(recursive: true);
      }
    });

    test('exists() is false for a missing file', () async {
      final v = VaultFile(p.join(tmp.path, 'absent.haven'));
      expect(await v.exists(), isFalse);
    });

    test('write creates the file when missing and skips backup', () async {
      final v = VaultFile(p.join(tmp.path, 'new.haven'));
      final payload = Uint8List.fromList(<int>[0xDE, 0xAD, 0xBE, 0xEF]);

      await v.write(payload);

      expect(await v.exists(), isTrue);
      expect(await v.read(), equals(payload));
      expect(v.backupFile.existsSync(), isFalse);
    });

    test('write on an existing file rotates the previous content into .bak',
        () async {
      final v = VaultFile(p.join(tmp.path, 'r.haven'));
      final v1 = Uint8List.fromList(<int>[1, 1, 1, 1]);
      final v2 = Uint8List.fromList(<int>[2, 2, 2, 2]);

      await v.write(v1);
      await v.write(v2);

      expect(await v.read(), equals(v2));
      expect(v.backupFile.existsSync(), isTrue);
      expect(await v.backupFile.readAsBytes(), equals(v1));
    });

    test('the backup is single-rolling: new write overwrites old .bak',
        () async {
      final v = VaultFile(p.join(tmp.path, 'roll.haven'));
      final v1 = Uint8List.fromList(<int>[1]);
      final v2 = Uint8List.fromList(<int>[2]);
      final v3 = Uint8List.fromList(<int>[3]);

      await v.write(v1);
      await v.write(v2);
      await v.write(v3);

      // Current file = v3, backup = v2 (the previous version), v1 is gone.
      expect(await v.read(), equals(v3));
      expect(await v.backupFile.readAsBytes(), equals(v2));
    });

    test('read on a missing file throws FileSystemException', () async {
      final v = VaultFile(p.join(tmp.path, 'gone.haven'));
      expect(v.read, throwsA(isA<FileSystemException>()));
    });

    test('deleteBackup removes the .bak when present and is a no-op otherwise',
        () async {
      final v = VaultFile(p.join(tmp.path, 'd.haven'));
      await v.write(Uint8List.fromList(<int>[1]));
      await v.write(Uint8List.fromList(<int>[2]));
      expect(v.backupFile.existsSync(), isTrue);

      await v.deleteBackup();
      expect(v.backupFile.existsSync(), isFalse);

      // Idempotent.
      await v.deleteBackup();
      expect(v.backupFile.existsSync(), isFalse);
    });
  });
}
