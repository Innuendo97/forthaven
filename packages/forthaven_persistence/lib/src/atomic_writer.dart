import 'dart:io';
import 'dart:typed_data';

/// Helper that replaces a file's contents atomically: write to a temp
/// file in the same directory, flush, then rename over the target.
///
/// `File.rename` is atomic on POSIX when source and destination are on
/// the same filesystem. On Windows it is *not* guaranteed atomic across
/// volumes; keep the destination and temp file on the same drive.
abstract final class AtomicWriter {
  /// Atomically replaces [destination] with [bytes].
  static Future<void> write(File destination, Uint8List bytes) async {
    final tmp = _tempFor(destination);
    final raf = await tmp.open(mode: FileMode.writeOnly);
    try {
      await raf.writeFrom(bytes);
      await raf.flush();
    } finally {
      await raf.close();
    }
    try {
      await tmp.rename(destination.path);
    } catch (_) {
      if (tmp.existsSync()) {
        try {
          tmp.deleteSync();
        } on FileSystemException {
          // Best-effort cleanup; the original failure is rethrown below.
        }
      }
      rethrow;
    }
  }

  static File _tempFor(File destination) {
    final unique = '${DateTime.now().microsecondsSinceEpoch}'
        '-${identityHashCode(destination)}';
    return File('${destination.path}.tmp.$unique');
  }
}
