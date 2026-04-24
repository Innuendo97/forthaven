import 'dart:typed_data';

/// Thrown when a [SecureBytes] is accessed after [SecureBytes.dispose].
class SecureBytesDisposedError extends StateError {
  SecureBytesDisposedError() : super('SecureBytes has been disposed.');
}

/// Fixed-length byte buffer for sensitive material (passwords, keys,
/// derived secrets).
///
/// Guarantees:
/// - Backing storage is a [Uint8List] allocated once.
/// - [dispose] overwrites every byte with `0x00` and marks the buffer
///   unusable; further reads via [bytes] throw [SecureBytesDisposedError].
/// - [toString] is intentionally not overridden to avoid accidental
///   logging of secret material.
final class SecureBytes {
  SecureBytes._(this._buffer);

  /// Allocate a zero-initialized buffer of [length] bytes.
  factory SecureBytes.allocate(int length) {
    if (length < 0) {
      throw ArgumentError.value(length, 'length', 'must be non-negative');
    }
    return SecureBytes._(Uint8List(length));
  }

  /// Copy [source] into a new SecureBytes. The source list is not
  /// retained; mutating it after construction does not affect this
  /// instance.
  factory SecureBytes.fromList(List<int> source) {
    return SecureBytes._(Uint8List.fromList(source));
  }

  final Uint8List _buffer;
  bool _disposed = false;

  /// Length in bytes. Safe to read after [dispose].
  int get length => _buffer.length;

  /// Whether [dispose] has been called.
  bool get isDisposed => _disposed;

  /// Direct access to the backing buffer. Throws if disposed.
  ///
  /// The returned [Uint8List] is the live storage — mutations are
  /// visible to subsequent reads and to [dispose] (which zeroes it).
  Uint8List get bytes {
    if (_disposed) {
      throw SecureBytesDisposedError();
    }
    return _buffer;
  }

  /// Overwrite the buffer with zeros and mark this instance disposed.
  ///
  /// Idempotent: calling more than once is a no-op after the first.
  void dispose() {
    if (_disposed) return;
    _buffer.fillRange(0, _buffer.length, 0);
    _disposed = true;
  }
}
