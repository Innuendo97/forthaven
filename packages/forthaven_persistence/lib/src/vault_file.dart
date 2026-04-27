import 'dart:io';
import 'dart:typed_data';

import 'package:forthaven_persistence/src/atomic_writer.dart';

/// File-system handle for a `.haven` vault.
///
/// Reading is a plain [File.readAsBytes]. Writing is atomic ([AtomicWriter])
/// and keeps a rolling `<path>.bak` of the previous on-disk version: the
/// existing file is copied to `.bak` (overwriting any earlier backup)
/// just before the new bytes replace it. Decryption and parsing are the
/// caller's job — this layer is byte-for-byte agnostic.
final class VaultFile {
  VaultFile(this.path);

  final String path;

  File get file => File(path);
  File get backupFile => File('$path.bak');

  Future<bool> exists() async => file.existsSync();

  Future<Uint8List> read() async {
    if (!file.existsSync()) {
      throw FileSystemException('vault file not found', path);
    }
    return file.readAsBytes();
  }

  Future<void> write(Uint8List bytes) async {
    if (file.existsSync()) {
      await file.copy(backupFile.path);
    }
    await AtomicWriter.write(file, bytes);
  }

  Future<void> deleteBackup() async {
    if (backupFile.existsSync()) {
      backupFile.deleteSync();
    }
  }
}
