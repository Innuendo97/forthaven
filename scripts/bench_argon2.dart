// ignore_for_file: invalid_use_of_visible_for_testing_member
//
// The benchmark exercises every preset, including `Argon2idParams.fast`,
// to give a sanity baseline. The script is dev-only tooling and is
// excluded from any production build.
//
// Argon2id calibration benchmark.
//
// Measures pure-Dart derivation time on this machine for each preset.
// Output is plain text only — no password, salt, or key bytes are
// printed. Intended to inform per-device parameter selection per
// FORTHAVEN_DESIGN.md §4.3 (target median ≤ 1.5 s on the production
// preset).
//
// Run from the workspace root:
//
//     dart run scripts/bench_argon2.dart

import 'dart:math';
import 'dart:typed_data';

import 'package:forthaven_core/forthaven_core.dart';

class _Stats {
  _Stats(this.minMs, this.medianMs, this.maxMs);
  final int minMs;
  final int medianMs;
  final int maxMs;
}

Future<_Stats> _measure(Argon2idParams params, {int runs = 3}) async {
  final argon = Argon2id();
  final password = SecureBytes.fromList(List<int>.filled(16, 0x42));
  final salt = Uint8List(32);
  final rng = Random(42);
  for (var i = 0; i < salt.length; i++) {
    salt[i] = rng.nextInt(256);
  }

  final samples = <int>[];
  for (var i = 0; i < runs; i++) {
    final sw = Stopwatch()..start();
    final key = await argon.deriveKey(
      password: SecureBytes.fromList(password.bytes),
      salt: salt,
      params: params,
    );
    sw.stop();
    key.dispose();
    samples.add(sw.elapsedMilliseconds);
  }
  password.dispose();
  samples.sort();
  return _Stats(samples.first, samples[samples.length ~/ 2], samples.last);
}

String _line(String label, Argon2idParams p, _Stats s) {
  return '$label  m=${p.memoryKiB} KiB  t=${p.iterations}  '
      'p=${p.parallelism}  '
      '→ min=${s.minMs} ms  median=${s.medianMs} ms  max=${s.maxMs} ms';
}

Future<void> main() async {
  // ignore: avoid_print
  print('forthaven Argon2id benchmark (pure-Dart, 3 runs each preset)');
  // ignore: avoid_print
  print('Note: cryptography_flutter (FFI) at app layer is ~50-100x faster.');
  // ignore: avoid_print
  print('');

  final fast = await _measure(Argon2idParams.fast());
  // ignore: avoid_print
  print(_line('fast        ', Argon2idParams.fast(), fast));

  final mobile = await _measure(Argon2idParams.mobileLowEnd());
  // ignore: avoid_print
  print(_line('mobileLowEnd', Argon2idParams.mobileLowEnd(), mobile));

  final prod = await _measure(Argon2idParams.production());
  // ignore: avoid_print
  print(_line('production  ', Argon2idParams.production(), prod));

  // ignore: avoid_print
  print('');
  if (prod.medianMs > 1500) {
    // ignore: avoid_print
    print('Suggestion: production median exceeds 1500 ms target.');
    // ignore: avoid_print
    print('Consider mobileLowEnd preset, or lower memoryKiB / iterations.');
  } else if (prod.medianMs < 500) {
    // ignore: avoid_print
    print('Suggestion: production median is well under target.');
    // ignore: avoid_print
    print('You can afford stronger parameters (e.g. memoryKiB=131072).');
  } else {
    // ignore: avoid_print
    print('Production parameters are within the 500-1500 ms target band.');
  }
}
