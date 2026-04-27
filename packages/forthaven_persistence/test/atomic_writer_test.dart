import 'dart:io';
import 'dart:typed_data';

import 'package:forthaven_persistence/forthaven_persistence.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  group('AtomicWriter', () {
    late Directory tmp;

    setUp(() {
      tmp = Directory.systemTemp.createTempSync('forthaven_atomic_');
    });

    tearDown(() {
      if (tmp.existsSync()) {
        tmp.deleteSync(recursive: true);
      }
    });

    test('writes bytes to a fresh file', () async {
      final f = File(p.join(tmp.path, 'fresh.bin'));
      final payload = Uint8List.fromList(
        List<int>.generate(64, (i) => i & 0xFF),
      );

      await AtomicWriter.write(f, payload);

      expect(f.existsSync(), isTrue);
      expect(await f.readAsBytes(), equals(payload));
    });

    test('replaces an existing file in place', () async {
      final f = File(p.join(tmp.path, 'existing.bin'));
      await f.writeAsBytes(Uint8List.fromList(List<int>.filled(32, 0xAA)));

      final next = Uint8List.fromList(List<int>.filled(32, 0xBB));
      await AtomicWriter.write(f, next);

      expect(await f.readAsBytes(), equals(next));
    });

    test('leaves no orphan .tmp.* files in the destination directory',
        () async {
      final f = File(p.join(tmp.path, 'clean.bin'));
      await AtomicWriter.write(f, Uint8List.fromList(<int>[1, 2, 3]));

      final residue = tmp.listSync().where(
            (e) => p.basename(e.path).contains('.tmp.'),
          );
      expect(residue, isEmpty);
    });
  });
}
