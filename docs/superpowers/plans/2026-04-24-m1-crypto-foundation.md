# M1 Crypto Foundation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Bootstrap the Flutter monorepo workspace and deliver the pure-Dart `forthaven_core` package: SecureBytes, Argon2id / XChaCha20-Poly1305 / HKDF wrappers, `.haven` v1 file format codec, data model, tests with ≥90% coverage on `crypto/` and `vault/`, Argon2 calibration benchmark, and CI.

**Architecture:** Pub Workspaces (Dart 3.5+) with root `forthaven_workspace` package and child `packages/forthaven_core/` (pure Dart, zero Flutter / `dart:io` deps). Header is bound as AAD by XChaCha20-Poly1305; no separate HMAC (ADR 0001). Core operates on `Uint8List` byte buffers; file I/O is deferred to M2/M3 at the app layer. Tests use `Argon2idParams.fast()` by default with a separate `@Tags(['slow'])` suite for production parameters.

**Tech Stack:** Dart 3.5+, `package:cryptography ^2.7`, `package:meta`, `package:test`, `package:coverage`, `very_good_analysis ^6`, GitHub Actions on Ubuntu.

**Spec reference:** `docs/superpowers/specs/2026-04-24-m1-crypto-foundation-design.md`.

**Working directory for all tasks:** `C:\workspace-project\forthaven-project\forthaven\` (the git repo on branch `develop`).

**Commit policy:** atomic per task, conventional commits, English subject only, **no body**, **no `Co-Authored-By` trailer**, no `git push`.

---

## File Structure

Files to be created across all tasks, grouped by area:

**Workspace root (`forthaven/`):**
- `pubspec.yaml` — root workspace + scripts package (`forthaven_workspace`)
- `analysis_options.yaml` — `very_good_analysis` lint profile
- `.gitignore` — Dart conventions
- `DECISIONS/0001-omit-header-hmac.md` — ADR
- `scripts/bench_argon2.dart` — calibration benchmark
- `.github/workflows/ci.yml` — CI workflow
- `.github/workflows/slow-tests.yml` — manual slow test workflow
- `.github/scripts/check_coverage.dart` — coverage gate script

**Package `packages/forthaven_core/`:**
- `pubspec.yaml`, `analysis_options.yaml`, `README.md`
- `lib/forthaven_core.dart` — public API barrel
- `lib/src/crypto/secure_bytes.dart`
- `lib/src/crypto/argon2id.dart`
- `lib/src/crypto/hkdf.dart`
- `lib/src/crypto/xchacha20_poly1305.dart`
- `lib/src/vault/vault_format.dart` — constants and header layout
- `lib/src/vault/vault_codec.dart` — deterministic JSON
- `lib/src/vault/vault_writer.dart`
- `lib/src/vault/vault_reader.dart`
- `lib/src/vault/exceptions.dart`
- `lib/src/model/entry_kind.dart`, `entry.dart`, `tag.dart`, `relation.dart`, `tombstone.dart`, `settings.dart`, `vault.dart`

**Tests under `packages/forthaven_core/test/`:**
- `crypto/secure_bytes_test.dart`
- `crypto/argon2id_test.dart`
- `crypto/argon2id_slow_test.dart`
- `crypto/hkdf_test.dart`
- `crypto/xchacha20_poly1305_test.dart`
- `vault/vault_codec_test.dart`
- `vault/vault_writer_test.dart`
- `vault/vault_reader_test.dart`
- `vault/vault_roundtrip_test.dart`
- `vault/vault_tamper_test.dart`
- `vault/vault_downgrade_test.dart`
- `vault/vault_wrong_passphrase_test.dart`
- `vault/golden/vault_v1_canonical.haven` (binary fixture, generated in test)
- `model/entry_test.dart`
- `model/vault_test.dart`

---

## Task 1: Bootstrap workspace + analysis options + gitignore

**Files:**
- Create: `pubspec.yaml`
- Create: `analysis_options.yaml`
- Create: `.gitignore`
- Create: `packages/forthaven_core/pubspec.yaml`
- Create: `packages/forthaven_core/analysis_options.yaml`
- Create: `packages/forthaven_core/lib/forthaven_core.dart`
- Create: `packages/forthaven_core/test/.gitkeep`

- [ ] **Step 1: Create root `pubspec.yaml` (workspace coordinator + scripts)**

```yaml
name: forthaven_workspace
description: >-
  Forthaven monorepo workspace coordinator. Hosts root-level scripts
  (benchmarks) and aggregates workspace packages.
publish_to: 'none'
version: 0.1.0

environment:
  sdk: ^3.5.0

workspace:
  - packages/forthaven_core

dev_dependencies:
  forthaven_core: any
  cryptography: ^2.7.0
  very_good_analysis: ^6.0.0
```

- [ ] **Step 2: Create root `analysis_options.yaml`**

```yaml
include: package:very_good_analysis/analysis_options.yaml

analyzer:
  language:
    strict-casts: true
    strict-inference: true
    strict-raw-types: true
  exclude:
    - "**/*.g.dart"
    - "**/*.freezed.dart"
    - "coverage/**"

linter:
  rules:
    public_member_api_docs: false
    avoid_print: true
```

- [ ] **Step 3: Create `.gitignore`**

```gitignore
# Dart / Pub
.dart_tool/
.packages
build/
pubspec.lock

# Coverage
coverage/

# IDE
.idea/
.vscode/
*.iml

# OS
.DS_Store
Thumbs.db
```

- [ ] **Step 4: Create `packages/forthaven_core/pubspec.yaml`**

```yaml
name: forthaven_core
description: >-
  Pure-Dart core of forthaven: cryptography wrappers, .haven file format
  codec, and data model. No Flutter / dart:io / dart:html dependencies.
publish_to: 'none'
version: 0.1.0

environment:
  sdk: ^3.5.0

resolution: workspace

dependencies:
  cryptography: ^2.7.0
  meta: ^1.15.0

dev_dependencies:
  test: ^1.25.0
  coverage: ^1.9.0
  very_good_analysis: ^6.0.0
```

- [ ] **Step 5: Create `packages/forthaven_core/analysis_options.yaml`**

```yaml
include: ../../analysis_options.yaml
```

- [ ] **Step 6: Create empty barrel `packages/forthaven_core/lib/forthaven_core.dart`**

```dart
/// forthaven_core — pure Dart core: crypto, vault format, model.
///
/// Public API is exported from this barrel. Internal implementation
/// lives under `lib/src/` and must not be imported directly.
library;

// Exports added incrementally by subsequent tasks.
```

- [ ] **Step 7: Create `packages/forthaven_core/test/.gitkeep`**

Empty file — placeholder so the directory is tracked before any tests exist.

- [ ] **Step 8: Run `dart pub get` from workspace root**

Run: `dart pub get`
Expected: `Got dependencies!` with no errors. Both `forthaven_workspace` and `forthaven_core` resolved.

- [ ] **Step 9: Run analyzer**

Run: `dart analyze --fatal-infos`
Expected: `No issues found!`

- [ ] **Step 10: Commit**

```bash
git add pubspec.yaml analysis_options.yaml .gitignore packages/forthaven_core/
git commit -m "chore(workspace): bootstrap pub workspace and analysis options"
```

---

## Task 2: ADR 0001 — omit HEADER_HMAC

**Files:**
- Create: `DECISIONS/0001-omit-header-hmac.md`

- [ ] **Step 1: Write the ADR**

```markdown
# 0001. Omit HEADER_HMAC field from `.haven` file format v1

Date: 2026-04-24
Status: accepted

## Context

`FORTHAVEN_DESIGN.md` §4.1 specifies the `.haven` binary file layout. The
schema lists a `HEADER_HMAC` field (32 bytes, HMAC-SHA256 over the header
with a key derived via HKDF from the master key) at the tail of the
header. The same section also notes that the entire header is bound as
**Associated Data (AAD)** of the XChaCha20-Poly1305 AEAD that protects
the payload, and explicitly recommends choosing one mechanism rather
than both.

## Options considered

1. **Keep both `HEADER_HMAC` and AAD binding.**
   - Pro: defence in depth, matches the literal schema.
   - Con: cryptographically redundant (AAD already authenticates every
     header byte under the same trust root); requires deriving and
     managing a second HMAC key; widens the attack surface (more code,
     more chances of error); 32 extra bytes per file.

2. **Use `HEADER_HMAC` only, omit AAD binding.**
   - Pro: header authentication is independent of the payload key.
   - Con: AAD support is built into the AEAD primitive; not using it
     wastes a free authentication channel and complicates the format.

3. **Use AAD binding only, omit `HEADER_HMAC` (chosen).**
   - Pro: minimal format; one key derivation path; the AEAD tag covers
     both ciphertext integrity and header integrity together; standard
     practice for AEAD-protected file formats (age, TinkBinaryFormat).
   - Con: tampering with the header is detected only at decrypt time
     (acceptable: a corrupt header would fail at the same point anyway).

## Decision

Adopt **Option 3**. The `.haven` v1 format omits `HEADER_HMAC`. The full
92-byte header (MAGIC, FORMAT_VER, KDF_ID, KDF_PARAMS, SALT, AEAD_ID,
NONCE, CIPHERTEXT_LEN) is passed as `aad` to XChaCha20-Poly1305.

`FORMAT_VER = 1` denotes this layout. Any future revision that
reintroduces a separate header MAC will use `FORMAT_VER ≥ 2`.

## Consequences

- Header is 92 bytes, not 124.
- Only one key is derived from the master key for v1: `data_key` via
  HKDF with `info = "forthaven-data-v1"`.
- Tampering with any header byte (e.g., downgrading `FORMAT_VER`,
  altering `KDF_PARAMS`) causes AEAD authentication to fail with
  `WrongPassphraseException` at decrypt time. This is the intended
  behaviour.
- Test coverage for tampering must include every header region, not
  just the ciphertext, to validate that AAD binding works.
```

- [ ] **Step 2: Commit**

```bash
git add DECISIONS/0001-omit-header-hmac.md
git commit -m "docs(adr): add ADR 0001 omit header HMAC"
```

---

## Task 3: `SecureBytes` with zero-out on dispose

**Files:**
- Create: `packages/forthaven_core/lib/src/crypto/secure_bytes.dart`
- Modify: `packages/forthaven_core/lib/forthaven_core.dart`
- Create: `packages/forthaven_core/test/crypto/secure_bytes_test.dart`

- [ ] **Step 1: Write the failing test**

Create `packages/forthaven_core/test/crypto/secure_bytes_test.dart`:

```dart
import 'dart:typed_data';

import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

void main() {
  group('SecureBytes', () {
    test('allocates a zero-initialized buffer of the requested length', () {
      final secure = SecureBytes.allocate(16);
      expect(secure.length, equals(16));
      expect(secure.bytes, equals(Uint8List(16)));
      secure.dispose();
    });

    test('fromList copies the source and does not retain a reference', () {
      final source = Uint8List.fromList(List<int>.generate(8, (i) => i + 1));
      final secure = SecureBytes.fromList(source);

      expect(secure.bytes, equals(source));

      // Mutating the source must not affect the SecureBytes copy.
      source.fillRange(0, source.length, 0xFF);
      expect(secure.bytes, isNot(equals(source)));
      expect(secure.bytes, equals(Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8])));

      secure.dispose();
    });

    test('zeroes the underlying buffer on dispose', () {
      final secure = SecureBytes.allocate(32);
      // Capture the underlying buffer reference BEFORE disposing.
      final buffer = secure.bytes;
      buffer.fillRange(0, buffer.length, 0xAB);
      expect(buffer.every((b) => b == 0xAB), isTrue);

      secure.dispose();

      // The captured buffer must now be all zeros.
      expect(buffer.every((b) => b == 0x00), isTrue);
    });

    test('dispose is idempotent', () {
      final secure = SecureBytes.allocate(8);
      secure.dispose();
      expect(secure.dispose, returnsNormally);
      expect(secure.isDisposed, isTrue);
    });

    test('accessing bytes after dispose throws SecureBytesDisposedError', () {
      final secure = SecureBytes.allocate(4);
      secure.dispose();
      expect(() => secure.bytes, throwsA(isA<SecureBytesDisposedError>()));
      expect(() => secure.length, returnsNormally); // length is safe to read
    });
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `dart test packages/forthaven_core/test/crypto/secure_bytes_test.dart`
Expected: COMPILE ERROR (`SecureBytes` and `SecureBytesDisposedError` are undefined).

- [ ] **Step 3: Implement `SecureBytes`**

Create `packages/forthaven_core/lib/src/crypto/secure_bytes.dart`:

```dart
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
```

- [ ] **Step 4: Wire the export**

Modify `packages/forthaven_core/lib/forthaven_core.dart` — replace the file's contents with:

```dart
/// forthaven_core — pure Dart core: crypto, vault format, model.
///
/// Public API is exported from this barrel. Internal implementation
/// lives under `lib/src/` and must not be imported directly.
library;

export 'src/crypto/secure_bytes.dart';
```

- [ ] **Step 5: Run test to verify it passes**

Run: `dart test packages/forthaven_core/test/crypto/secure_bytes_test.dart`
Expected: 5 tests passed.

- [ ] **Step 6: Run analyzer**

Run: `dart analyze --fatal-infos`
Expected: `No issues found!`

- [ ] **Step 7: Commit**

```bash
git add packages/forthaven_core/lib/src/crypto/secure_bytes.dart \
        packages/forthaven_core/lib/forthaven_core.dart \
        packages/forthaven_core/test/crypto/secure_bytes_test.dart
git commit -m "feat(crypto): add SecureBytes with zero-out on dispose"
```

---

## Task 4: Argon2id wrapper + params + tests

**Files:**
- Create: `packages/forthaven_core/lib/src/crypto/argon2id.dart`
- Modify: `packages/forthaven_core/lib/forthaven_core.dart`
- Create: `packages/forthaven_core/test/crypto/argon2id_test.dart`
- Create: `packages/forthaven_core/test/crypto/argon2id_slow_test.dart`

- [ ] **Step 1: Write the failing fast test**

Create `packages/forthaven_core/test/crypto/argon2id_test.dart`:

```dart
import 'dart:typed_data';

import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

void main() {
  group('Argon2idParams', () {
    test('production has m=65536, t=3, p=4, hashLength=32', () {
      final p = Argon2idParams.production();
      expect(p.memoryKiB, equals(65536));
      expect(p.iterations, equals(3));
      expect(p.parallelism, equals(4));
      expect(p.hashLength, equals(32));
    });

    test('mobileLowEnd has m=19456, t=2, p=1', () {
      final p = Argon2idParams.mobileLowEnd();
      expect(p.memoryKiB, equals(19456));
      expect(p.iterations, equals(2));
      expect(p.parallelism, equals(1));
    });

    test('encode produces 16 bytes (m|t|p|reserved, BE 4-byte each)', () {
      final p = Argon2idParams.production();
      final bytes = p.encode();
      expect(bytes.length, equals(16));
      // memoryKiB = 65536 = 0x00010000 BE
      expect(bytes.sublist(0, 4), equals([0x00, 0x01, 0x00, 0x00]));
      // iterations = 3
      expect(bytes.sublist(4, 8), equals([0x00, 0x00, 0x00, 0x03]));
      // parallelism = 4
      expect(bytes.sublist(8, 12), equals([0x00, 0x00, 0x00, 0x04]));
      // reserved = 0
      expect(bytes.sublist(12, 16), equals([0, 0, 0, 0]));
    });

    test('decode is the inverse of encode for all factory presets', () {
      for (final p in [
        Argon2idParams.production(),
        Argon2idParams.mobileLowEnd(),
        Argon2idParams.fast(),
      ]) {
        final round = Argon2idParams.decode(p.encode());
        expect(round.memoryKiB, equals(p.memoryKiB));
        expect(round.iterations, equals(p.iterations));
        expect(round.parallelism, equals(p.parallelism));
      }
    });

    test('decode rejects buffers of wrong length', () {
      expect(
        () => Argon2idParams.decode(Uint8List(15)),
        throwsArgumentError,
      );
    });
  });

  group('Argon2id (fast params)', () {
    test('derives a key of the requested length deterministically', () async {
      final argon = Argon2id();
      final password = SecureBytes.fromList(
        Uint8List.fromList('correct horse battery staple'.codeUnits),
      );
      final salt = Uint8List.fromList(List<int>.generate(32, (i) => i));
      final params = Argon2idParams.fast();

      final keyA = await argon.deriveKey(
        password: password,
        salt: salt,
        params: params,
      );
      final keyB = await argon.deriveKey(
        password: SecureBytes.fromList(password.bytes),
        salt: salt,
        params: params,
      );

      expect(keyA.length, equals(32));
      expect(keyA.bytes, equals(keyB.bytes));

      keyA.dispose();
      keyB.dispose();
      password.dispose();
    });

    test('different salts yield different keys for the same password',
        () async {
      final argon = Argon2id();
      final password = SecureBytes.fromList('hunter2'.codeUnits);
      final saltA = Uint8List(32)..[0] = 0xAA;
      final saltB = Uint8List(32)..[0] = 0xBB;
      final params = Argon2idParams.fast();

      final keyA = await argon.deriveKey(
        password: password,
        salt: saltA,
        params: params,
      );
      final keyB = await argon.deriveKey(
        password: SecureBytes.fromList(password.bytes),
        salt: saltB,
        params: params,
      );

      expect(keyA.bytes, isNot(equals(keyB.bytes)));

      keyA.dispose();
      keyB.dispose();
      password.dispose();
    });

    test('regression vector — fast params freeze a known output', () async {
      // Locked output for cryptography package Argon2id at fast params.
      // Regenerate this vector explicitly when bumping the cryptography
      // package major version (treat it as a behavioural contract).
      final argon = Argon2id();
      final password = SecureBytes.fromList(
        List<int>.filled(32, 0x01),
      );
      final salt = Uint8List.fromList(List<int>.filled(16, 0x02));
      final params = Argon2idParams.fast();

      final key = await argon.deriveKey(
        password: password,
        salt: salt,
        params: params,
      );

      // First execution: print, copy hex into the expected list, then
      // remove the print statement before committing. The TEST AS
      // CHECKED IN must contain the real hex bytes — no print().
      const expectedHex = <int>[
        // FILL ME: 32 bytes captured on first run, then frozen.
      ];
      expect(key.bytes, equals(expectedHex));

      key.dispose();
      password.dispose();
    }, skip: 'Fill expectedHex on first run, then enable.');
  });
}
```

> Note: the regression vector test is marked `skip` until its expected
> bytes are captured during step 5. Do not commit a `print()` call.
> The procedure to fill `expectedHex` is in step 6.

- [ ] **Step 2: Run test — confirm compile failure**

Run: `dart test packages/forthaven_core/test/crypto/argon2id_test.dart`
Expected: COMPILE ERROR (`Argon2id`, `Argon2idParams` undefined).

- [ ] **Step 3: Implement `Argon2idParams` and `Argon2id`**

Create `packages/forthaven_core/lib/src/crypto/argon2id.dart`:

```dart
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart' as c;
import 'package:meta/meta.dart';

import 'secure_bytes.dart';

/// Argon2id calibration parameters.
///
/// Memory is in KiB. The encoded form is fixed at 16 bytes
/// (`m|t|p|reserved`, each a 4-byte big-endian unsigned integer) and
/// is stored verbatim in the `.haven` file header.
@immutable
final class Argon2idParams {
  const Argon2idParams({
    required this.memoryKiB,
    required this.iterations,
    required this.parallelism,
    this.hashLength = 32,
  })  : assert(memoryKiB > 0, 'memoryKiB must be positive'),
        assert(iterations > 0, 'iterations must be positive'),
        assert(parallelism > 0, 'parallelism must be positive'),
        assert(hashLength > 0, 'hashLength must be positive');

  /// Desktop default per design §4.3 (m=64 MiB, t=3, p=4).
  factory Argon2idParams.production() => const Argon2idParams(
        memoryKiB: 65536,
        iterations: 3,
        parallelism: 4,
      );

  /// Mobile low-end default per design §4.3 (m=19 MiB, t=2, p=1).
  factory Argon2idParams.mobileLowEnd() => const Argon2idParams(
        memoryKiB: 19456,
        iterations: 2,
        parallelism: 1,
      );

  /// Reduced parameters for fast unit tests. Not for production use.
  @visibleForTesting
  factory Argon2idParams.fast() => const Argon2idParams(
        memoryKiB: 8192,
        iterations: 1,
        parallelism: 1,
      );

  final int memoryKiB;
  final int iterations;
  final int parallelism;
  final int hashLength;

  /// Encode as 16 bytes (`m|t|p|reserved` BE, 4 bytes each).
  Uint8List encode() {
    final out = ByteData(16)
      ..setUint32(0, memoryKiB)
      ..setUint32(4, iterations)
      ..setUint32(8, parallelism)
      ..setUint32(12, 0);
    return out.buffer.asUint8List();
  }

  /// Decode a 16-byte buffer produced by [encode].
  static Argon2idParams decode(Uint8List bytes) {
    if (bytes.length != 16) {
      throw ArgumentError.value(
        bytes.length,
        'bytes.length',
        'KDF_PARAMS must be exactly 16 bytes',
      );
    }
    final view = ByteData.sublistView(bytes);
    return Argon2idParams(
      memoryKiB: view.getUint32(0),
      iterations: view.getUint32(4),
      parallelism: view.getUint32(8),
    );
  }
}

/// Argon2id key derivation wrapper.
///
/// Delegates to `package:cryptography`'s pure-Dart implementation. At
/// the Flutter app layer, calling `FlutterCryptography.enable()` swaps
/// in native FFI implementations transparently.
final class Argon2id {
  Argon2id();

  Future<SecureBytes> deriveKey({
    required SecureBytes password,
    required Uint8List salt,
    required Argon2idParams params,
  }) async {
    final algorithm = c.Argon2id(
      memory: params.memoryKiB,
      parallelism: params.parallelism,
      iterations: params.iterations,
      hashLength: params.hashLength,
    );
    final secret = c.SecretKey(password.bytes);
    final derived = await algorithm.deriveKey(
      secretKey: secret,
      nonce: salt,
    );
    final keyBytes = await derived.extractBytes();
    return SecureBytes.fromList(keyBytes);
  }
}
```

- [ ] **Step 4: Wire the export**

Modify `packages/forthaven_core/lib/forthaven_core.dart` — append after the existing export:

```dart
export 'src/crypto/argon2id.dart';
```

The full file should now contain both exports.

- [ ] **Step 5: Run the non-skipped tests to verify they pass**

Run: `dart test packages/forthaven_core/test/crypto/argon2id_test.dart`
Expected: 7 tests passed, 1 skipped.

- [ ] **Step 6: Capture and freeze the regression vector**

Temporarily add to the body of the `'regression vector — fast params freeze a known output'` test, just after `final key = await argon.deriveKey(...)`:

```dart
// ignore: avoid_print
print(key.bytes.map((b) => '0x${b.toRadixString(16).padLeft(2, '0')}').join(', '));
```

Run: `dart test packages/forthaven_core/test/crypto/argon2id_test.dart -n 'regression' --run-skipped`
Expected: prints 32 hex bytes; test will fail because `expectedHex` is empty.

Copy the printed bytes into `expectedHex`. Remove both the `print` line **and** the `skip:` argument. Keep the `// ignore: avoid_print` line removed too.

Re-run: `dart test packages/forthaven_core/test/crypto/argon2id_test.dart`
Expected: 8 tests passed, 0 skipped.

- [ ] **Step 7: Write the slow test for production parameters**

Create `packages/forthaven_core/test/crypto/argon2id_slow_test.dart`:

```dart
@Tags(['slow'])
library;

import 'dart:typed_data';

import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

void main() {
  group('Argon2id (production params, slow)', () {
    test('regression vector at production parameters', () async {
      final argon = Argon2id();
      final password = SecureBytes.fromList(List<int>.filled(32, 0x01));
      final salt = Uint8List.fromList(List<int>.filled(16, 0x02));
      final params = Argon2idParams.production();

      final key = await argon.deriveKey(
        password: password,
        salt: salt,
        params: params,
      );

      // Captured once at production params; treat as behavioural
      // contract for the cryptography package.
      const expectedHex = <int>[
        // FILL ME: 32 bytes captured on first run.
      ];
      expect(key.bytes, equals(expectedHex));

      key.dispose();
      password.dispose();
    }, timeout: const Timeout(Duration(minutes: 5)), skip: 'Fill expectedHex on first run.');
  });
}
```

To capture the production vector: same procedure as fast vector. Run with `dart test packages/forthaven_core/test/crypto/argon2id_slow_test.dart --tags slow --run-skipped`. This may take 30–60s with pure-Dart Argon2id. Once captured, fill `expectedHex` and remove the `skip:` argument.

- [ ] **Step 8: Configure tag handling**

Add a `dart_test.yaml` at `packages/forthaven_core/dart_test.yaml`:

```yaml
tags:
  slow:
    skip: "by default; opt in with --tags slow"
```

- [ ] **Step 9: Run the default suite (slow excluded)**

Run: `dart test`  (in `packages/forthaven_core/`)
Expected: argon2id_test passes, argon2id_slow_test is reported as skipped due to tag.

- [ ] **Step 10: Run the slow suite once to confirm it works**

Run: `dart test --tags slow`  (in `packages/forthaven_core/`)
Expected: slow vector test passes (after step 7 capture).

- [ ] **Step 11: Run analyzer**

Run: `dart analyze --fatal-infos`
Expected: `No issues found!`

- [ ] **Step 12: Commit**

```bash
git add packages/forthaven_core/lib/src/crypto/argon2id.dart \
        packages/forthaven_core/lib/forthaven_core.dart \
        packages/forthaven_core/test/crypto/argon2id_test.dart \
        packages/forthaven_core/test/crypto/argon2id_slow_test.dart \
        packages/forthaven_core/dart_test.yaml
git commit -m "feat(crypto): add Argon2id wrapper with calibratable params"
```

---

## Task 5: XChaCha20-Poly1305 wrapper + tests

**Files:**
- Create: `packages/forthaven_core/lib/src/crypto/xchacha20_poly1305.dart`
- Modify: `packages/forthaven_core/lib/forthaven_core.dart`
- Create: `packages/forthaven_core/test/crypto/xchacha20_poly1305_test.dart`

- [ ] **Step 1: Write the failing test**

Create `packages/forthaven_core/test/crypto/xchacha20_poly1305_test.dart`:

```dart
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart' as c;
import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

void main() {
  group('XChaCha20Poly1305', () {
    final aead = XChaCha20Poly1305();

    test('round-trip with random key, nonce, plaintext, AAD', () async {
      final rng = Random.secure();
      final key = SecureBytes.fromList(
        List<int>.generate(32, (_) => rng.nextInt(256)),
      );
      final nonce = Uint8List.fromList(
        List<int>.generate(24, (_) => rng.nextInt(256)),
      );
      final plaintext = Uint8List.fromList(
        List<int>.generate(1024, (_) => rng.nextInt(256)),
      );
      final aad = Uint8List.fromList(
        List<int>.generate(64, (_) => rng.nextInt(256)),
      );

      final ct = await aead.encrypt(
        key: key,
        nonce: nonce,
        plaintext: plaintext,
        aad: aad,
      );

      // Output is ciphertext (== plaintext.length) + 16-byte tag.
      expect(ct.length, equals(plaintext.length + 16));

      final pt = await aead.decrypt(
        key: SecureBytes.fromList(key.bytes),
        nonce: nonce,
        ciphertextWithTag: ct,
        aad: aad,
      );
      expect(pt, equals(plaintext));

      key.dispose();
    });

    test('empty plaintext round-trip', () async {
      final key = SecureBytes.fromList(List<int>.filled(32, 0x42));
      final nonce = Uint8List.fromList(List<int>.filled(24, 0x24));
      final aad = Uint8List(0);

      final ct = await aead.encrypt(
        key: key,
        nonce: nonce,
        plaintext: Uint8List(0),
        aad: aad,
      );
      expect(ct.length, equals(16)); // tag only

      final pt = await aead.decrypt(
        key: SecureBytes.fromList(key.bytes),
        nonce: nonce,
        ciphertextWithTag: ct,
        aad: aad,
      );
      expect(pt, isEmpty);
      key.dispose();
    });

    test('1 MiB plaintext round-trip', () async {
      final rng = Random.secure();
      final key = SecureBytes.fromList(
        List<int>.generate(32, (_) => rng.nextInt(256)),
      );
      final nonce = Uint8List.fromList(
        List<int>.generate(24, (_) => rng.nextInt(256)),
      );
      final plaintext = Uint8List(1024 * 1024);
      for (var i = 0; i < plaintext.length; i++) {
        plaintext[i] = i & 0xFF;
      }

      final ct = await aead.encrypt(
        key: key,
        nonce: nonce,
        plaintext: plaintext,
        aad: Uint8List(0),
      );
      final pt = await aead.decrypt(
        key: SecureBytes.fromList(key.bytes),
        nonce: nonce,
        ciphertextWithTag: ct,
        aad: Uint8List(0),
      );
      expect(pt, equals(plaintext));
      key.dispose();
    });

    test('tampering with ciphertext byte fails authentication', () async {
      final key = SecureBytes.fromList(List<int>.filled(32, 1));
      final nonce = Uint8List.fromList(List<int>.filled(24, 2));
      final pt = Uint8List.fromList(List<int>.generate(64, (i) => i));

      final ct = await aead.encrypt(
        key: key,
        nonce: nonce,
        plaintext: pt,
        aad: Uint8List(0),
      );
      // Flip a bit in the first ciphertext byte.
      ct[0] ^= 0x01;

      expect(
        () => aead.decrypt(
          key: SecureBytes.fromList(key.bytes),
          nonce: nonce,
          ciphertextWithTag: ct,
          aad: Uint8List(0),
        ),
        throwsA(isA<c.SecretBoxAuthenticationError>()),
      );
      key.dispose();
    });

    test('tampering with the tag fails authentication', () async {
      final key = SecureBytes.fromList(List<int>.filled(32, 1));
      final nonce = Uint8List.fromList(List<int>.filled(24, 2));
      final pt = Uint8List.fromList(List<int>.generate(16, (i) => i));

      final ct = await aead.encrypt(
        key: key,
        nonce: nonce,
        plaintext: pt,
        aad: Uint8List(0),
      );
      // Flip a bit in the last byte (tag region).
      ct[ct.length - 1] ^= 0x01;

      expect(
        () => aead.decrypt(
          key: SecureBytes.fromList(key.bytes),
          nonce: nonce,
          ciphertextWithTag: ct,
          aad: Uint8List(0),
        ),
        throwsA(isA<c.SecretBoxAuthenticationError>()),
      );
      key.dispose();
    });

    test('decrypt with wrong key fails authentication', () async {
      final key = SecureBytes.fromList(List<int>.filled(32, 1));
      final wrongKey = SecureBytes.fromList(List<int>.filled(32, 2));
      final nonce = Uint8List.fromList(List<int>.filled(24, 0));
      final pt = Uint8List.fromList([1, 2, 3, 4, 5]);

      final ct = await aead.encrypt(
        key: key,
        nonce: nonce,
        plaintext: pt,
        aad: Uint8List(0),
      );

      expect(
        () => aead.decrypt(
          key: wrongKey,
          nonce: nonce,
          ciphertextWithTag: ct,
          aad: Uint8List(0),
        ),
        throwsA(isA<c.SecretBoxAuthenticationError>()),
      );
      key.dispose();
      wrongKey.dispose();
    });

    test('decrypt with wrong AAD fails authentication', () async {
      final key = SecureBytes.fromList(List<int>.filled(32, 1));
      final nonce = Uint8List.fromList(List<int>.filled(24, 0));
      final pt = Uint8List.fromList([1, 2, 3]);
      final aadGood = Uint8List.fromList([0xAA]);
      final aadBad = Uint8List.fromList([0xBB]);

      final ct = await aead.encrypt(
        key: key,
        nonce: nonce,
        plaintext: pt,
        aad: aadGood,
      );

      expect(
        () => aead.decrypt(
          key: SecureBytes.fromList(key.bytes),
          nonce: nonce,
          ciphertextWithTag: ct,
          aad: aadBad,
        ),
        throwsA(isA<c.SecretBoxAuthenticationError>()),
      );
      key.dispose();
    });

    test('encrypt rejects nonces shorter than 24 bytes', () async {
      final key = SecureBytes.fromList(List<int>.filled(32, 0));
      expect(
        () => aead.encrypt(
          key: key,
          nonce: Uint8List(12),
          plaintext: Uint8List(0),
          aad: Uint8List(0),
        ),
        throwsArgumentError,
      );
      key.dispose();
    });

    test('encrypt rejects keys not 32 bytes', () async {
      final shortKey = SecureBytes.fromList(List<int>.filled(16, 0));
      expect(
        () => aead.encrypt(
          key: shortKey,
          nonce: Uint8List(24),
          plaintext: Uint8List(0),
          aad: Uint8List(0),
        ),
        throwsArgumentError,
      );
      shortKey.dispose();
    });
  });
}
```

- [ ] **Step 2: Run test — confirm compile failure**

Run: `dart test packages/forthaven_core/test/crypto/xchacha20_poly1305_test.dart`
Expected: COMPILE ERROR (`XChaCha20Poly1305` undefined).

- [ ] **Step 3: Implement the wrapper**

Create `packages/forthaven_core/lib/src/crypto/xchacha20_poly1305.dart`:

```dart
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart' as c;

import 'secure_bytes.dart';

/// XChaCha20-Poly1305 AEAD wrapper.
///
/// Output of [encrypt] is `ciphertext || tag`, where `tag` is the
/// trailing 16-byte Poly1305 authenticator. [decrypt] expects the same
/// concatenated layout.
final class XChaCha20Poly1305 {
  XChaCha20Poly1305();

  static const int _nonceLength = 24;
  static const int _keyLength = 32;
  static const int _tagLength = 16;

  final c.Xchacha20 _algorithm = c.Xchacha20.poly1305Aead();

  Future<Uint8List> encrypt({
    required SecureBytes key,
    required Uint8List nonce,
    required Uint8List plaintext,
    required Uint8List aad,
  }) async {
    _checkKey(key);
    _checkNonce(nonce);

    final box = await _algorithm.encrypt(
      plaintext,
      secretKey: c.SecretKey(key.bytes),
      nonce: nonce,
      aad: aad,
    );

    final out = Uint8List(box.cipherText.length + _tagLength)
      ..setRange(0, box.cipherText.length, box.cipherText)
      ..setRange(box.cipherText.length, box.cipherText.length + _tagLength,
          box.mac.bytes);
    return out;
  }

  Future<Uint8List> decrypt({
    required SecureBytes key,
    required Uint8List nonce,
    required Uint8List ciphertextWithTag,
    required Uint8List aad,
  }) async {
    _checkKey(key);
    _checkNonce(nonce);
    if (ciphertextWithTag.length < _tagLength) {
      throw ArgumentError.value(
        ciphertextWithTag.length,
        'ciphertextWithTag.length',
        'must be at least $_tagLength bytes (tag only)',
      );
    }

    final ctLen = ciphertextWithTag.length - _tagLength;
    final cipherText = Uint8List.sublistView(ciphertextWithTag, 0, ctLen);
    final tag = Uint8List.sublistView(ciphertextWithTag, ctLen);

    final box = c.SecretBox(
      cipherText,
      nonce: nonce,
      mac: c.Mac(tag),
    );

    final pt = await _algorithm.decrypt(
      box,
      secretKey: c.SecretKey(key.bytes),
      aad: aad,
    );
    return Uint8List.fromList(pt);
  }

  void _checkKey(SecureBytes key) {
    if (key.length != _keyLength) {
      throw ArgumentError.value(
        key.length,
        'key.length',
        'must be exactly $_keyLength bytes',
      );
    }
  }

  void _checkNonce(Uint8List nonce) {
    if (nonce.length != _nonceLength) {
      throw ArgumentError.value(
        nonce.length,
        'nonce.length',
        'must be exactly $_nonceLength bytes',
      );
    }
  }
}
```

- [ ] **Step 4: Wire the export**

Append to `packages/forthaven_core/lib/forthaven_core.dart`:

```dart
export 'src/crypto/xchacha20_poly1305.dart';
```

- [ ] **Step 5: Run tests to verify they pass**

Run: `dart test packages/forthaven_core/test/crypto/xchacha20_poly1305_test.dart`
Expected: all 9 tests pass.

- [ ] **Step 6: Run analyzer**

Run: `dart analyze --fatal-infos`
Expected: `No issues found!`

- [ ] **Step 7: Commit**

```bash
git add packages/forthaven_core/lib/src/crypto/xchacha20_poly1305.dart \
        packages/forthaven_core/lib/forthaven_core.dart \
        packages/forthaven_core/test/crypto/xchacha20_poly1305_test.dart
git commit -m "feat(crypto): add XChaCha20-Poly1305 AEAD wrapper"
```

---

## Task 6: HKDF-SHA256 wrapper + RFC 5869 vectors

**Files:**
- Create: `packages/forthaven_core/lib/src/crypto/hkdf.dart`
- Modify: `packages/forthaven_core/lib/forthaven_core.dart`
- Create: `packages/forthaven_core/test/crypto/hkdf_test.dart`

- [ ] **Step 1: Write the failing test (RFC 5869 vectors)**

Create `packages/forthaven_core/test/crypto/hkdf_test.dart`:

```dart
import 'dart:convert';
import 'dart:typed_data';

import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

Uint8List hex(String s) {
  final cleaned = s.replaceAll(RegExp(r'\s'), '');
  return Uint8List.fromList([
    for (var i = 0; i < cleaned.length; i += 2)
      int.parse(cleaned.substring(i, i + 2), radix: 16),
  ]);
}

void main() {
  group('HKDF-SHA256 (RFC 5869)', () {
    test('A.1 — basic test case', () async {
      final ikm = SecureBytes.fromList(hex('0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b'));
      final salt = hex('000102030405060708090a0b0c');
      final info = hex('f0f1f2f3f4f5f6f7f8f9');
      final expected = hex(
        '3cb25f25faacd57a90434f64d0362f2a'
        '2d2d0a90cf1a5a4c5db02d56ecc4c5bf'
        '34007208d5b887185865',
      );

      final okm = await Hkdf.deriveSha256(
        ikm: ikm,
        salt: salt,
        info: info,
        length: 42,
      );
      expect(okm, equals(expected));
      ikm.dispose();
    });

    test('A.2 — longer inputs/outputs', () async {
      final ikm = SecureBytes.fromList(hex(
        '000102030405060708090a0b0c0d0e0f'
        '101112131415161718191a1b1c1d1e1f'
        '202122232425262728292a2b2c2d2e2f'
        '303132333435363738393a3b3c3d3e3f'
        '404142434445464748494a4b4c4d4e4f',
      ));
      final salt = hex(
        '606162636465666768696a6b6c6d6e6f'
        '707172737475767778797a7b7c7d7e7f'
        '808182838485868788898a8b8c8d8e8f'
        '909192939495969798999a9b9c9d9e9f'
        'a0a1a2a3a4a5a6a7a8a9aaabacadaeaf',
      );
      final info = hex(
        'b0b1b2b3b4b5b6b7b8b9babbbcbdbebf'
        'c0c1c2c3c4c5c6c7c8c9cacbcccdcecf'
        'd0d1d2d3d4d5d6d7d8d9dadbdcdddedf'
        'e0e1e2e3e4e5e6e7e8e9eaebecedeeef'
        'f0f1f2f3f4f5f6f7f8f9fafbfcfdfeff',
      );
      final expected = hex(
        'b11e398dc80327a1c8e7f78c596a4934'
        '4f012eda2d4efad8a050cc4c19afa97c'
        '59045a99cac7827271cb41c65e590e09'
        'da3275600c2f09b8367793a9aca3db71'
        'cc30c58179ec3e87c14c01d5c1f3434f'
        '1d87',
      );

      final okm = await Hkdf.deriveSha256(
        ikm: ikm,
        salt: salt,
        info: info,
        length: 82,
      );
      expect(okm, equals(expected));
      ikm.dispose();
    });

    test('A.3 — zero-length salt and info', () async {
      final ikm = SecureBytes.fromList(hex('0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b'));
      final expected = hex(
        '8da4e775a563c18f715f802a063c5a31'
        'b8a11f5c5ee1879ec3454e5f3c738d2d'
        '9d201395faa4b61a96c8',
      );

      final okm = await Hkdf.deriveSha256(
        ikm: ikm,
        salt: Uint8List(0),
        info: Uint8List(0),
        length: 42,
      );
      expect(okm, equals(expected));
      ikm.dispose();
    });

    test('default output length is 32', () async {
      final ikm = SecureBytes.fromList(utf8.encode('master_key'));
      final okm = await Hkdf.deriveSha256(
        ikm: ikm,
        salt: utf8.encode('salt') as Uint8List,
        info: utf8.encode('forthaven-data-v1') as Uint8List,
      );
      expect(okm.length, equals(32));
      ikm.dispose();
    });
  });
}
```

- [ ] **Step 2: Run test — confirm compile failure**

Run: `dart test packages/forthaven_core/test/crypto/hkdf_test.dart`
Expected: COMPILE ERROR (`Hkdf` undefined).

- [ ] **Step 3: Implement HKDF-SHA256 wrapper**

Create `packages/forthaven_core/lib/src/crypto/hkdf.dart`:

```dart
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart' as c;

import 'secure_bytes.dart';

/// HKDF-SHA256 wrapper (RFC 5869).
abstract final class Hkdf {
  static Future<Uint8List> deriveSha256({
    required SecureBytes ikm,
    required Uint8List salt,
    required Uint8List info,
    int length = 32,
  }) async {
    if (length <= 0) {
      throw ArgumentError.value(length, 'length', 'must be positive');
    }
    final algorithm = c.Hkdf(
      hmac: c.Hmac.sha256(),
      outputLength: length,
    );
    final derived = await algorithm.deriveKey(
      secretKey: c.SecretKey(ikm.bytes),
      nonce: salt,
      info: info,
    );
    final out = await derived.extractBytes();
    return Uint8List.fromList(out);
  }
}
```

- [ ] **Step 4: Wire the export**

Append to `packages/forthaven_core/lib/forthaven_core.dart`:

```dart
export 'src/crypto/hkdf.dart';
```

- [ ] **Step 5: Run tests to verify they pass**

Run: `dart test packages/forthaven_core/test/crypto/hkdf_test.dart`
Expected: 4 tests pass.

- [ ] **Step 6: Run analyzer**

Run: `dart analyze --fatal-infos`
Expected: `No issues found!`

- [ ] **Step 7: Commit**

```bash
git add packages/forthaven_core/lib/src/crypto/hkdf.dart \
        packages/forthaven_core/lib/forthaven_core.dart \
        packages/forthaven_core/test/crypto/hkdf_test.dart
git commit -m "feat(crypto): add HKDF-SHA256 wrapper"
```

---

## Task 7: Data model classes (Vault, Entry, Tag, Relation, Tombstone, Settings)

**Files:**
- Create: `packages/forthaven_core/lib/src/model/entry_kind.dart`
- Create: `packages/forthaven_core/lib/src/model/entry.dart`
- Create: `packages/forthaven_core/lib/src/model/tag.dart`
- Create: `packages/forthaven_core/lib/src/model/relation.dart`
- Create: `packages/forthaven_core/lib/src/model/tombstone.dart`
- Create: `packages/forthaven_core/lib/src/model/settings.dart`
- Create: `packages/forthaven_core/lib/src/model/vault.dart`
- Modify: `packages/forthaven_core/lib/forthaven_core.dart`
- Create: `packages/forthaven_core/test/model/entry_test.dart`
- Create: `packages/forthaven_core/test/model/vault_test.dart`

- [ ] **Step 1: Write the failing test**

Create `packages/forthaven_core/test/model/entry_test.dart`:

```dart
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
```

Create `packages/forthaven_core/test/model/vault_test.dart`:

```dart
import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

void main() {
  group('Vault', () {
    test('toJson / fromJson round-trip preserves all sections', () {
      final v = Vault(
        schemaVersion: 1,
        vaultId: '01HXYZ',
        createdAt: DateTime.utc(2026, 4, 24, 12),
        updatedAt: DateTime.utc(2026, 4, 24, 13),
        entries: [
          Entry(
            id: 'e1',
            title: 'mail',
            kind: EntryKind.password,
            tagIds: const [],
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
            version: 1,
            data: const {'password': 'pw'},
          ),
        ],
        tags: const [Tag(id: 't1', name: 'work', color: '#8AB4FF')],
        relations: const [
          Relation(from: 'e1', to: 'e1', kind: RelationKind.alias),
        ],
        deletedTombstones: [
          Tombstone(id: 'e0', deletedAt: DateTime.utc(2026, 1, 1)),
        ],
        settings: const Settings(
          autoLockSeconds: 300,
          clipboardClearSeconds: 20,
          defaultPasswordPolicy: PasswordPolicy(
            length: 20,
            symbols: true,
            ambiguous: false,
          ),
        ),
      );

      final back = Vault.fromJson(v.toJson());
      expect(back, equals(v));
    });

    test('empty vault round-trips', () {
      final v = Vault.emptyAt(DateTime.utc(2026, 4, 24, 12), vaultId: 'vid');
      final back = Vault.fromJson(v.toJson());
      expect(back, equals(v));
      expect(back.entries, isEmpty);
      expect(back.tags, isEmpty);
      expect(back.relations, isEmpty);
      expect(back.deletedTombstones, isEmpty);
    });
  });
}
```

- [ ] **Step 2: Run tests — confirm compile failure**

Run: `dart test packages/forthaven_core/test/model/`
Expected: COMPILE ERROR (model classes undefined).

- [ ] **Step 3: Implement `EntryKind`**

Create `packages/forthaven_core/lib/src/model/entry_kind.dart`:

```dart
/// Discriminated union of supported entry payload shapes (design §3.2).
enum EntryKind {
  password('password'),
  secureNote('secure_note'),
  identity('identity'),
  card('card'),
  sshKey('ssh_key'),
  totp('totp'),
  fileBlob('file_blob'),
  custom('custom');

  const EntryKind(this.wireName);

  /// Stable JSON serialization label.
  final String wireName;

  static EntryKind fromWireName(String name) {
    for (final v in EntryKind.values) {
      if (v.wireName == name) return v;
    }
    throw ArgumentError.value(name, 'name', 'unknown EntryKind');
  }
}
```

- [ ] **Step 4: Implement `Entry`**

Create `packages/forthaven_core/lib/src/model/entry.dart`:

```dart
import 'package:meta/meta.dart';

import 'entry_kind.dart';

@immutable
final class Entry {
  Entry({
    required this.id,
    required this.title,
    required this.kind,
    required List<String> tagIds,
    required this.createdAt,
    required this.updatedAt,
    required this.version,
    required Map<String, Object?> data,
  })  : tagIds = List<String>.unmodifiable(tagIds),
        data = Map<String, Object?>.unmodifiable(data);

  final String id;
  final String title;
  final EntryKind kind;
  final List<String> tagIds;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int version;
  final Map<String, Object?> data;

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'kind': kind.wireName,
        'tag_ids': tagIds,
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'version': version,
        'data': data,
      };

  static Entry fromJson(Map<String, Object?> json) {
    return Entry(
      id: json['id']! as String,
      title: json['title']! as String,
      kind: EntryKind.fromWireName(json['kind']! as String),
      tagIds: (json['tag_ids']! as List).cast<String>(),
      createdAt: DateTime.parse(json['created_at']! as String),
      updatedAt: DateTime.parse(json['updated_at']! as String),
      version: json['version']! as int,
      data: Map<String, Object?>.from(json['data']! as Map),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Entry &&
        other.id == id &&
        other.title == title &&
        other.kind == kind &&
        _listEq(other.tagIds, tagIds) &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt &&
        other.version == version &&
        _mapEq(other.data, data);
  }

  @override
  int get hashCode => Object.hash(
        id,
        title,
        kind,
        Object.hashAll(tagIds),
        createdAt,
        updatedAt,
        version,
        Object.hashAllUnordered(data.entries.map((e) => Object.hash(e.key, e.value))),
      );
}

bool _listEq<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool _mapEq(Map<String, Object?> a, Map<String, Object?> b) {
  if (a.length != b.length) return false;
  for (final key in a.keys) {
    if (!b.containsKey(key)) return false;
    if (a[key] != b[key]) return false;
  }
  return true;
}
```

- [ ] **Step 5: Implement `Tag`, `Relation`, `Tombstone`, `Settings`**

Create `packages/forthaven_core/lib/src/model/tag.dart`:

```dart
import 'package:meta/meta.dart';

@immutable
final class Tag {
  const Tag({required this.id, required this.name, required this.color});

  final String id;
  final String name;
  final String color; // "#RRGGBB"

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'color': color,
      };

  static Tag fromJson(Map<String, Object?> j) => Tag(
        id: j['id']! as String,
        name: j['name']! as String,
        color: j['color']! as String,
      );

  @override
  bool operator ==(Object o) =>
      o is Tag && o.id == id && o.name == name && o.color == color;

  @override
  int get hashCode => Object.hash(id, name, color);
}
```

Create `packages/forthaven_core/lib/src/model/relation.dart`:

```dart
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

  final String from;
  final String to;
  final RelationKind kind;

  Map<String, Object?> toJson() => {
        'from': from,
        'to': to,
        'kind': kind.wireName,
      };

  static Relation fromJson(Map<String, Object?> j) => Relation(
        from: j['from']! as String,
        to: j['to']! as String,
        kind: RelationKind.fromWireName(j['kind']! as String),
      );

  @override
  bool operator ==(Object o) =>
      o is Relation && o.from == from && o.to == to && o.kind == kind;

  @override
  int get hashCode => Object.hash(from, to, kind);
}
```

Create `packages/forthaven_core/lib/src/model/tombstone.dart`:

```dart
import 'package:meta/meta.dart';

@immutable
final class Tombstone {
  const Tombstone({required this.id, required this.deletedAt});

  final String id;
  final DateTime deletedAt;

  Map<String, Object?> toJson() => {
        'id': id,
        'deleted_at': deletedAt.toUtc().toIso8601String(),
      };

  static Tombstone fromJson(Map<String, Object?> j) => Tombstone(
        id: j['id']! as String,
        deletedAt: DateTime.parse(j['deleted_at']! as String),
      );

  @override
  bool operator ==(Object o) =>
      o is Tombstone && o.id == id && o.deletedAt == deletedAt;

  @override
  int get hashCode => Object.hash(id, deletedAt);
}
```

Create `packages/forthaven_core/lib/src/model/settings.dart`:

```dart
import 'package:meta/meta.dart';

@immutable
final class PasswordPolicy {
  const PasswordPolicy({
    required this.length,
    required this.symbols,
    required this.ambiguous,
  });

  final int length;
  final bool symbols;
  final bool ambiguous;

  Map<String, Object?> toJson() => {
        'ambiguous': ambiguous,
        'length': length,
        'symbols': symbols,
      };

  static PasswordPolicy fromJson(Map<String, Object?> j) => PasswordPolicy(
        length: j['length']! as int,
        symbols: j['symbols']! as bool,
        ambiguous: j['ambiguous']! as bool,
      );

  @override
  bool operator ==(Object o) =>
      o is PasswordPolicy &&
      o.length == length &&
      o.symbols == symbols &&
      o.ambiguous == ambiguous;

  @override
  int get hashCode => Object.hash(length, symbols, ambiguous);
}

@immutable
final class Settings {
  const Settings({
    required this.defaultPasswordPolicy,
    required this.autoLockSeconds,
    required this.clipboardClearSeconds,
  });

  final PasswordPolicy defaultPasswordPolicy;
  final int autoLockSeconds;
  final int clipboardClearSeconds;

  Map<String, Object?> toJson() => {
        'auto_lock_seconds': autoLockSeconds,
        'clipboard_clear_seconds': clipboardClearSeconds,
        'default_password_policy': defaultPasswordPolicy.toJson(),
      };

  static Settings fromJson(Map<String, Object?> j) => Settings(
        defaultPasswordPolicy: PasswordPolicy.fromJson(
          j['default_password_policy']! as Map<String, Object?>,
        ),
        autoLockSeconds: j['auto_lock_seconds']! as int,
        clipboardClearSeconds: j['clipboard_clear_seconds']! as int,
      );

  static const Settings defaults = Settings(
    defaultPasswordPolicy:
        PasswordPolicy(length: 20, symbols: true, ambiguous: false),
    autoLockSeconds: 300,
    clipboardClearSeconds: 20,
  );

  @override
  bool operator ==(Object o) =>
      o is Settings &&
      o.defaultPasswordPolicy == defaultPasswordPolicy &&
      o.autoLockSeconds == autoLockSeconds &&
      o.clipboardClearSeconds == clipboardClearSeconds;

  @override
  int get hashCode => Object.hash(
        defaultPasswordPolicy,
        autoLockSeconds,
        clipboardClearSeconds,
      );
}
```

- [ ] **Step 6: Implement `Vault`**

Create `packages/forthaven_core/lib/src/model/vault.dart`:

```dart
import 'package:meta/meta.dart';

import 'entry.dart';
import 'relation.dart';
import 'settings.dart';
import 'tag.dart';
import 'tombstone.dart';

@immutable
final class Vault {
  Vault({
    required this.schemaVersion,
    required this.vaultId,
    required this.createdAt,
    required this.updatedAt,
    required List<Entry> entries,
    required List<Tag> tags,
    required List<Relation> relations,
    required List<Tombstone> deletedTombstones,
    required this.settings,
  })  : entries = List<Entry>.unmodifiable(entries),
        tags = List<Tag>.unmodifiable(tags),
        relations = List<Relation>.unmodifiable(relations),
        deletedTombstones = List<Tombstone>.unmodifiable(deletedTombstones);

  factory Vault.emptyAt(DateTime now, {required String vaultId}) => Vault(
        schemaVersion: 1,
        vaultId: vaultId,
        createdAt: now,
        updatedAt: now,
        entries: const [],
        tags: const [],
        relations: const [],
        deletedTombstones: const [],
        settings: Settings.defaults,
      );

  final int schemaVersion;
  final String vaultId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<Entry> entries;
  final List<Tag> tags;
  final List<Relation> relations;
  final List<Tombstone> deletedTombstones;
  final Settings settings;

  Map<String, Object?> toJson() => {
        'created_at': createdAt.toUtc().toIso8601String(),
        'deleted_tombstones': [for (final t in deletedTombstones) t.toJson()],
        'entries': [for (final e in entries) e.toJson()],
        'relations': [for (final r in relations) r.toJson()],
        'schema_version': schemaVersion,
        'settings': settings.toJson(),
        'tags': [for (final t in tags) t.toJson()],
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'vault_id': vaultId,
      };

  static Vault fromJson(Map<String, Object?> j) => Vault(
        schemaVersion: j['schema_version']! as int,
        vaultId: j['vault_id']! as String,
        createdAt: DateTime.parse(j['created_at']! as String),
        updatedAt: DateTime.parse(j['updated_at']! as String),
        entries: [
          for (final e in j['entries']! as List)
            Entry.fromJson((e as Map).cast<String, Object?>()),
        ],
        tags: [
          for (final t in j['tags']! as List)
            Tag.fromJson((t as Map).cast<String, Object?>()),
        ],
        relations: [
          for (final r in j['relations']! as List)
            Relation.fromJson((r as Map).cast<String, Object?>()),
        ],
        deletedTombstones: [
          for (final t in j['deleted_tombstones']! as List)
            Tombstone.fromJson((t as Map).cast<String, Object?>()),
        ],
        settings: Settings.fromJson(
          (j['settings']! as Map).cast<String, Object?>(),
        ),
      );

  @override
  bool operator ==(Object o) {
    if (identical(this, o)) return true;
    return o is Vault &&
        o.schemaVersion == schemaVersion &&
        o.vaultId == vaultId &&
        o.createdAt == createdAt &&
        o.updatedAt == updatedAt &&
        _listEq(o.entries, entries) &&
        _listEq(o.tags, tags) &&
        _listEq(o.relations, relations) &&
        _listEq(o.deletedTombstones, deletedTombstones) &&
        o.settings == settings;
  }

  @override
  int get hashCode => Object.hash(
        schemaVersion,
        vaultId,
        createdAt,
        updatedAt,
        Object.hashAll(entries),
        Object.hashAll(tags),
        Object.hashAll(relations),
        Object.hashAll(deletedTombstones),
        settings,
      );
}

bool _listEq<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
```

- [ ] **Step 7: Wire exports**

Append to `packages/forthaven_core/lib/forthaven_core.dart`:

```dart
export 'src/model/entry.dart';
export 'src/model/entry_kind.dart';
export 'src/model/relation.dart';
export 'src/model/settings.dart';
export 'src/model/tag.dart';
export 'src/model/tombstone.dart';
export 'src/model/vault.dart';
```

- [ ] **Step 8: Run tests**

Run: `dart test packages/forthaven_core/test/model/`
Expected: 5 tests pass.

- [ ] **Step 9: Run analyzer**

Run: `dart analyze --fatal-infos`
Expected: `No issues found!`

- [ ] **Step 10: Commit**

```bash
git add packages/forthaven_core/lib/src/model/ \
        packages/forthaven_core/lib/forthaven_core.dart \
        packages/forthaven_core/test/model/
git commit -m "feat(model): add Vault, Entry, Relation, Tombstone, Tag, Settings"
```

---

## Task 8: Deterministic JSON codec

**Files:**
- Create: `packages/forthaven_core/lib/src/vault/vault_codec.dart`
- Modify: `packages/forthaven_core/lib/forthaven_core.dart`
- Create: `packages/forthaven_core/test/vault/vault_codec_test.dart`

- [ ] **Step 1: Write the failing test**

Create `packages/forthaven_core/test/vault/vault_codec_test.dart`:

```dart
import 'dart:convert';
import 'dart:typed_data';

import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

void main() {
  group('VaultCodec.encodeDeterministic', () {
    test('produces alphabetically sorted keys at every level', () {
      final input = <String, Object?>{
        'b': 1,
        'a': {'z': 1, 'y': 2},
        'c': [
          {'k': 1, 'j': 2},
          {'b': 3, 'a': 4},
        ],
      };
      final bytes = VaultCodec.encodeDeterministic(input);
      final s = utf8.decode(bytes);
      expect(s, equals('{"a":{"y":2,"z":1},"b":1,"c":[{"j":2,"k":1},{"a":4,"b":3}]}'));
    });

    test('two model-equal vaults serialize to identical bytes', () {
      final v1 = Vault.emptyAt(DateTime.utc(2026, 4, 24, 12), vaultId: 'vid');
      final v2 = Vault.emptyAt(DateTime.utc(2026, 4, 24, 12), vaultId: 'vid');
      final b1 = VaultCodec.encodeDeterministic(v1.toJson());
      final b2 = VaultCodec.encodeDeterministic(v2.toJson());
      expect(b1, equals(b2));
    });

    test('round-trip via decodeJson preserves the value', () {
      final input = <String, Object?>{
        'unicode': 'caffè ☕',
        'nested': {
          'list': [1, 2, 3],
          'flag': true,
          'maybe': null,
        },
      };
      final bytes = VaultCodec.encodeDeterministic(input);
      final back = VaultCodec.decodeJson(bytes);
      expect(back, equals(input));
    });

    test('emits UTF-8 with no whitespace', () {
      final bytes = VaultCodec.encodeDeterministic({'k': 'v'});
      expect(utf8.decode(bytes), equals('{"k":"v"}'));
    });

    test('decodeJson rejects empty input', () {
      expect(
        () => VaultCodec.decodeJson(Uint8List(0)),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
```

- [ ] **Step 2: Run test — confirm compile failure**

Run: `dart test packages/forthaven_core/test/vault/vault_codec_test.dart`
Expected: COMPILE ERROR (`VaultCodec` undefined).

- [ ] **Step 3: Implement the codec**

Create `packages/forthaven_core/lib/src/vault/vault_codec.dart`:

```dart
import 'dart:convert';
import 'dart:typed_data';

/// JSON codec with deterministic key ordering.
///
/// Encoding sorts every map's keys alphabetically (recursively),
/// emits UTF-8 with no whitespace, and preserves list order.
abstract final class VaultCodec {
  static Uint8List encodeDeterministic(Object? value) {
    final sorted = _sortRecursively(value);
    final s = jsonEncode(sorted);
    return Uint8List.fromList(utf8.encode(s));
  }

  static Object? decodeJson(Uint8List bytes) {
    if (bytes.isEmpty) {
      throw const FormatException('VaultCodec.decodeJson: empty input');
    }
    return jsonDecode(utf8.decode(bytes));
  }

  static Object? _sortRecursively(Object? v) {
    if (v is Map) {
      final keys = v.keys.cast<String>().toList()..sort();
      final out = <String, Object?>{};
      for (final k in keys) {
        out[k] = _sortRecursively(v[k]);
      }
      return out;
    }
    if (v is List) {
      return [for (final item in v) _sortRecursively(item)];
    }
    return v;
  }
}
```

- [ ] **Step 4: Wire the export**

Append to `packages/forthaven_core/lib/forthaven_core.dart`:

```dart
export 'src/vault/vault_codec.dart';
```

- [ ] **Step 5: Run tests**

Run: `dart test packages/forthaven_core/test/vault/vault_codec_test.dart`
Expected: 5 tests pass.

- [ ] **Step 6: Run analyzer**

Run: `dart analyze --fatal-infos`
Expected: `No issues found!`

- [ ] **Step 7: Commit**

```bash
git add packages/forthaven_core/lib/src/vault/vault_codec.dart \
        packages/forthaven_core/lib/forthaven_core.dart \
        packages/forthaven_core/test/vault/vault_codec_test.dart
git commit -m "feat(vault): add deterministic JSON codec"
```

---

## Task 9: `vault_format.dart` constants and exceptions

**Files:**
- Create: `packages/forthaven_core/lib/src/vault/vault_format.dart`
- Create: `packages/forthaven_core/lib/src/vault/exceptions.dart`
- Modify: `packages/forthaven_core/lib/forthaven_core.dart`

This task introduces format constants and exception types used by the Writer/Reader. No standalone test — coverage comes via Tasks 10–11.

- [ ] **Step 1: Create `vault_format.dart`**

```dart
/// Layout constants for the `.haven` v1 file format.
///
/// See `docs/superpowers/specs/2026-04-24-m1-crypto-foundation-design.md`
/// §5 for the byte-by-byte definition.
abstract final class VaultFormat {
  static const List<int> magic = [0x46, 0x4F, 0x52, 0x54, 0x48, 0x56, 0x45, 0x4E]; // "FORTHVEN"
  static const int formatVersion = 1;
  static const int kdfIdArgon2id = 0x01;
  static const int aeadIdXChaCha20Poly1305 = 0x01;

  // Field offsets within the header (inclusive start, exclusive end).
  static const int magicOffset = 0;
  static const int magicLength = 8;

  static const int formatVerOffset = 8;
  static const int formatVerLength = 2;

  static const int kdfIdOffset = 10;
  static const int kdfIdLength = 1;

  static const int kdfParamsOffset = 11;
  static const int kdfParamsLength = 16;

  static const int saltOffset = 27;
  static const int saltLength = 32;

  static const int aeadIdOffset = 59;
  static const int aeadIdLength = 1;

  static const int nonceOffset = 60;
  static const int nonceLength = 24;

  static const int ciphertextLenOffset = 84;
  static const int ciphertextLenLength = 8;

  static const int headerLength = 92;
  static const int tagLength = 16;

  static const String hkdfInfoData = 'forthaven-data-v1';
}
```

- [ ] **Step 2: Create `exceptions.dart`**

```dart
class WrongPassphraseException implements Exception {
  WrongPassphraseException();
  @override
  String toString() => 'WrongPassphraseException: authentication failed';
}

class UnsupportedFormatVersionException implements Exception {
  UnsupportedFormatVersionException(this.version);
  final int version;
  @override
  String toString() =>
      'UnsupportedFormatVersionException: format version $version is not supported';
}

class InvalidVaultFormatException implements FormatException {
  InvalidVaultFormatException(this.message);

  @override
  final String message;

  @override
  Object? get source => null;

  @override
  int? get offset => null;

  @override
  String toString() => 'InvalidVaultFormatException: $message';
}
```

- [ ] **Step 3: Wire exports**

Append to `packages/forthaven_core/lib/forthaven_core.dart`:

```dart
export 'src/vault/exceptions.dart';
export 'src/vault/vault_format.dart';
```

- [ ] **Step 4: Run analyzer**

Run: `dart analyze --fatal-infos`
Expected: `No issues found!`

- [ ] **Step 5: Commit**

```bash
git add packages/forthaven_core/lib/src/vault/vault_format.dart \
        packages/forthaven_core/lib/src/vault/exceptions.dart \
        packages/forthaven_core/lib/forthaven_core.dart
git commit -m "feat(vault): add file format constants and exception types"
```

---

## Task 10: `VaultWriter` producing `.haven` bytes

**Files:**
- Create: `packages/forthaven_core/lib/src/vault/vault_writer.dart`
- Modify: `packages/forthaven_core/lib/forthaven_core.dart`
- Create: `packages/forthaven_core/test/vault/vault_writer_test.dart`

- [ ] **Step 1: Write the failing test**

Create `packages/forthaven_core/test/vault/vault_writer_test.dart`:

```dart
import 'dart:typed_data';

import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

void main() {
  group('VaultWriter', () {
    test('produces a buffer with correct magic and FORMAT_VER=1', () async {
      final v = Vault.emptyAt(DateTime.utc(2026, 4, 24, 12), vaultId: 'vid');
      final pwd = SecureBytes.fromList('hunter2'.codeUnits);
      final out = await VaultWriter().encode(
        vault: v,
        passphrase: pwd,
        params: Argon2idParams.fast(),
      );

      expect(out.sublist(0, 8), equals(VaultFormat.magic));
      expect(
        ByteData.sublistView(out, VaultFormat.formatVerOffset).getUint16(0),
        equals(1),
      );
      expect(out[VaultFormat.kdfIdOffset], equals(VaultFormat.kdfIdArgon2id));
      expect(
        out[VaultFormat.aeadIdOffset],
        equals(VaultFormat.aeadIdXChaCha20Poly1305),
      );

      pwd.dispose();
    });

    test('output length is header + ciphertext_len + tag', () async {
      final v = Vault.emptyAt(DateTime.utc(2026, 4, 24, 12), vaultId: 'vid');
      final pwd = SecureBytes.fromList('p'.codeUnits);
      final out = await VaultWriter().encode(
        vault: v,
        passphrase: pwd,
        params: Argon2idParams.fast(),
      );

      final ctLen = ByteData.sublistView(out, VaultFormat.ciphertextLenOffset)
          .getUint64(0);
      expect(
        out.length,
        equals(VaultFormat.headerLength + ctLen + VaultFormat.tagLength),
      );

      pwd.dispose();
    });

    test('encoded KDF_PARAMS round-trip equals input', () async {
      final v = Vault.emptyAt(DateTime.utc(2026), vaultId: 'x');
      final pwd = SecureBytes.fromList('p'.codeUnits);
      final params = Argon2idParams.fast();
      final out = await VaultWriter().encode(
        vault: v,
        passphrase: pwd,
        params: params,
      );

      final paramBytes = Uint8List.sublistView(
        out,
        VaultFormat.kdfParamsOffset,
        VaultFormat.kdfParamsOffset + VaultFormat.kdfParamsLength,
      );
      final back = Argon2idParams.decode(Uint8List.fromList(paramBytes));
      expect(back.memoryKiB, equals(params.memoryKiB));
      expect(back.iterations, equals(params.iterations));
      expect(back.parallelism, equals(params.parallelism));

      pwd.dispose();
    });
  });
}
```

- [ ] **Step 2: Run test — confirm compile failure**

Run: `dart test packages/forthaven_core/test/vault/vault_writer_test.dart`
Expected: COMPILE ERROR (`VaultWriter` undefined).

- [ ] **Step 3: Implement `VaultWriter`**

Create `packages/forthaven_core/lib/src/vault/vault_writer.dart`:

```dart
import 'dart:math';
import 'dart:typed_data';

import '../crypto/argon2id.dart';
import '../crypto/hkdf.dart';
import '../crypto/secure_bytes.dart';
import '../crypto/xchacha20_poly1305.dart';
import '../model/vault.dart';
import 'vault_codec.dart';
import 'vault_format.dart';

final class VaultWriter {
  VaultWriter({Random? random}) : _random = random ?? Random.secure();

  final Random _random;
  final Argon2id _argon = Argon2id();
  final XChaCha20Poly1305 _aead = XChaCha20Poly1305();

  Future<Uint8List> encode({
    required Vault vault,
    required SecureBytes passphrase,
    required Argon2idParams params,
  }) async {
    final salt = _randomBytes(VaultFormat.saltLength);
    final nonce = _randomBytes(VaultFormat.nonceLength);

    final masterKey = await _argon.deriveKey(
      password: passphrase,
      salt: salt,
      params: params,
    );
    try {
      final dataKeyBytes = await Hkdf.deriveSha256(
        ikm: masterKey,
        salt: salt,
        info: Uint8List.fromList(VaultFormat.hkdfInfoData.codeUnits),
      );
      final dataKey = SecureBytes.fromList(dataKeyBytes);
      try {
        final plaintext = VaultCodec.encodeDeterministic(vault.toJson());

        // Build header (length unknown until ciphertext computed; we
        // patch CIPHERTEXT_LEN after).
        final header = _buildHeader(
          params: params,
          salt: salt,
          nonce: nonce,
          ciphertextLen: plaintext.length,
        );

        final ctWithTag = await _aead.encrypt(
          key: dataKey,
          nonce: nonce,
          plaintext: plaintext,
          aad: header,
        );

        final out = Uint8List(header.length + ctWithTag.length)
          ..setRange(0, header.length, header)
          ..setRange(header.length, header.length + ctWithTag.length,
              ctWithTag);
        return out;
      } finally {
        dataKey.dispose();
      }
    } finally {
      masterKey.dispose();
    }
  }

  Uint8List _randomBytes(int length) {
    final out = Uint8List(length);
    for (var i = 0; i < length; i++) {
      out[i] = _random.nextInt(256);
    }
    return out;
  }

  Uint8List _buildHeader({
    required Argon2idParams params,
    required Uint8List salt,
    required Uint8List nonce,
    required int ciphertextLen,
  }) {
    final header = Uint8List(VaultFormat.headerLength);
    header.setRange(VaultFormat.magicOffset,
        VaultFormat.magicOffset + VaultFormat.magicLength, VaultFormat.magic);
    final view = ByteData.sublistView(header);
    view.setUint16(VaultFormat.formatVerOffset, VaultFormat.formatVersion);
    header[VaultFormat.kdfIdOffset] = VaultFormat.kdfIdArgon2id;
    header.setRange(
      VaultFormat.kdfParamsOffset,
      VaultFormat.kdfParamsOffset + VaultFormat.kdfParamsLength,
      params.encode(),
    );
    header.setRange(
      VaultFormat.saltOffset,
      VaultFormat.saltOffset + VaultFormat.saltLength,
      salt,
    );
    header[VaultFormat.aeadIdOffset] = VaultFormat.aeadIdXChaCha20Poly1305;
    header.setRange(
      VaultFormat.nonceOffset,
      VaultFormat.nonceOffset + VaultFormat.nonceLength,
      nonce,
    );
    view.setUint64(VaultFormat.ciphertextLenOffset, ciphertextLen);
    return header;
  }
}
```

- [ ] **Step 4: Wire the export**

Append to `packages/forthaven_core/lib/forthaven_core.dart`:

```dart
export 'src/vault/vault_writer.dart';
```

- [ ] **Step 5: Run tests**

Run: `dart test packages/forthaven_core/test/vault/vault_writer_test.dart`
Expected: 3 tests pass.

- [ ] **Step 6: Run analyzer**

Run: `dart analyze --fatal-infos`
Expected: `No issues found!`

- [ ] **Step 7: Commit**

```bash
git add packages/forthaven_core/lib/src/vault/vault_writer.dart \
        packages/forthaven_core/lib/forthaven_core.dart \
        packages/forthaven_core/test/vault/vault_writer_test.dart
git commit -m "feat(vault): add VaultWriter producing .haven bytes"
```

---

## Task 11: `VaultReader` parsing `.haven` bytes

**Files:**
- Create: `packages/forthaven_core/lib/src/vault/vault_reader.dart`
- Modify: `packages/forthaven_core/lib/forthaven_core.dart`
- Create: `packages/forthaven_core/test/vault/vault_reader_test.dart`

- [ ] **Step 1: Write the failing test**

Create `packages/forthaven_core/test/vault/vault_reader_test.dart`:

```dart
import 'dart:typed_data';

import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

void main() {
  group('VaultReader', () {
    test('rejects buffer shorter than minimum file', () async {
      expect(
        () => VaultReader().decode(
          bytes: Uint8List(VaultFormat.headerLength - 1),
          passphrase: SecureBytes.fromList('p'.codeUnits),
        ),
        throwsA(isA<InvalidVaultFormatException>()),
      );
    });

    test('rejects buffer with wrong MAGIC', () async {
      final bad = Uint8List(VaultFormat.headerLength + VaultFormat.tagLength);
      // Default 0-filled magic does not match "FORTHVEN".
      expect(
        () => VaultReader().decode(
          bytes: bad,
          passphrase: SecureBytes.fromList('p'.codeUnits),
        ),
        throwsA(isA<InvalidVaultFormatException>()),
      );
    });

    test('rejects unsupported FORMAT_VER', () async {
      final v = Vault.emptyAt(DateTime.utc(2026), vaultId: 'x');
      final pwd = SecureBytes.fromList('pp'.codeUnits);
      final bytes = await VaultWriter().encode(
        vault: v,
        passphrase: pwd,
        params: Argon2idParams.fast(),
      );
      // Patch FORMAT_VER to 99.
      ByteData.sublistView(bytes, VaultFormat.formatVerOffset).setUint16(0, 99);

      expect(
        () => VaultReader().decode(
          bytes: bytes,
          passphrase: SecureBytes.fromList(pwd.bytes),
        ),
        throwsA(isA<UnsupportedFormatVersionException>()),
      );
      pwd.dispose();
    });

    test('round-trip empty vault: encoded → decoded yields equal Vault',
        () async {
      final v = Vault.emptyAt(DateTime.utc(2026, 4, 24, 12), vaultId: 'vid');
      final pwd = SecureBytes.fromList('correct horse battery staple'.codeUnits);
      final bytes = await VaultWriter().encode(
        vault: v,
        passphrase: pwd,
        params: Argon2idParams.fast(),
      );
      final back = await VaultReader().decode(
        bytes: bytes,
        passphrase: SecureBytes.fromList(pwd.bytes),
      );
      expect(back, equals(v));
      pwd.dispose();
    });
  });
}
```

- [ ] **Step 2: Run test — confirm compile failure**

Run: `dart test packages/forthaven_core/test/vault/vault_reader_test.dart`
Expected: COMPILE ERROR (`VaultReader` undefined).

- [ ] **Step 3: Implement `VaultReader`**

Create `packages/forthaven_core/lib/src/vault/vault_reader.dart`:

```dart
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart' as c;

import '../crypto/argon2id.dart';
import '../crypto/hkdf.dart';
import '../crypto/secure_bytes.dart';
import '../crypto/xchacha20_poly1305.dart';
import '../model/vault.dart';
import 'exceptions.dart';
import 'vault_codec.dart';
import 'vault_format.dart';

final class VaultReader {
  VaultReader();

  final Argon2id _argon = Argon2id();
  final XChaCha20Poly1305 _aead = XChaCha20Poly1305();

  Future<Vault> decode({
    required Uint8List bytes,
    required SecureBytes passphrase,
  }) async {
    if (bytes.length < VaultFormat.headerLength + VaultFormat.tagLength) {
      throw InvalidVaultFormatException(
        'buffer is shorter than minimum .haven file (${bytes.length} bytes)',
      );
    }

    // MAGIC.
    for (var i = 0; i < VaultFormat.magicLength; i++) {
      if (bytes[VaultFormat.magicOffset + i] != VaultFormat.magic[i]) {
        throw InvalidVaultFormatException('MAGIC bytes mismatch');
      }
    }

    final view = ByteData.sublistView(bytes);
    final formatVer = view.getUint16(VaultFormat.formatVerOffset);
    if (formatVer != VaultFormat.formatVersion) {
      throw UnsupportedFormatVersionException(formatVer);
    }

    if (bytes[VaultFormat.kdfIdOffset] != VaultFormat.kdfIdArgon2id) {
      throw InvalidVaultFormatException(
        'unsupported KDF_ID 0x${bytes[VaultFormat.kdfIdOffset].toRadixString(16)}',
      );
    }
    if (bytes[VaultFormat.aeadIdOffset] !=
        VaultFormat.aeadIdXChaCha20Poly1305) {
      throw InvalidVaultFormatException(
        'unsupported AEAD_ID 0x${bytes[VaultFormat.aeadIdOffset].toRadixString(16)}',
      );
    }

    final params = Argon2idParams.decode(
      Uint8List.fromList(
        Uint8List.sublistView(
          bytes,
          VaultFormat.kdfParamsOffset,
          VaultFormat.kdfParamsOffset + VaultFormat.kdfParamsLength,
        ),
      ),
    );
    final salt = Uint8List.fromList(
      Uint8List.sublistView(
        bytes,
        VaultFormat.saltOffset,
        VaultFormat.saltOffset + VaultFormat.saltLength,
      ),
    );
    final nonce = Uint8List.fromList(
      Uint8List.sublistView(
        bytes,
        VaultFormat.nonceOffset,
        VaultFormat.nonceOffset + VaultFormat.nonceLength,
      ),
    );
    final ctLen = view.getUint64(VaultFormat.ciphertextLenOffset);
    final expectedTotal =
        VaultFormat.headerLength + ctLen + VaultFormat.tagLength;
    if (bytes.length != expectedTotal) {
      throw InvalidVaultFormatException(
        'declared CIPHERTEXT_LEN ($ctLen) inconsistent with buffer length',
      );
    }

    final header = Uint8List.fromList(
      Uint8List.sublistView(bytes, 0, VaultFormat.headerLength),
    );
    final ctWithTag = Uint8List.fromList(
      Uint8List.sublistView(bytes, VaultFormat.headerLength),
    );

    final masterKey = await _argon.deriveKey(
      password: passphrase,
      salt: salt,
      params: params,
    );
    try {
      final dataKeyBytes = await Hkdf.deriveSha256(
        ikm: masterKey,
        salt: salt,
        info: Uint8List.fromList(VaultFormat.hkdfInfoData.codeUnits),
      );
      final dataKey = SecureBytes.fromList(dataKeyBytes);
      try {
        final Uint8List plaintext;
        try {
          plaintext = await _aead.decrypt(
            key: dataKey,
            nonce: nonce,
            ciphertextWithTag: ctWithTag,
            aad: header,
          );
        } on c.SecretBoxAuthenticationError {
          throw WrongPassphraseException();
        }

        final json = VaultCodec.decodeJson(plaintext);
        if (json is! Map) {
          throw InvalidVaultFormatException(
            'decrypted payload is not a JSON object',
          );
        }
        return Vault.fromJson(json.cast<String, Object?>());
      } finally {
        dataKey.dispose();
      }
    } finally {
      masterKey.dispose();
    }
  }
}
```

- [ ] **Step 4: Wire the export**

Append to `packages/forthaven_core/lib/forthaven_core.dart`:

```dart
export 'src/vault/vault_reader.dart';
```

- [ ] **Step 5: Run tests**

Run: `dart test packages/forthaven_core/test/vault/vault_reader_test.dart`
Expected: 4 tests pass.

- [ ] **Step 6: Run analyzer**

Run: `dart analyze --fatal-infos`
Expected: `No issues found!`

- [ ] **Step 7: Commit**

```bash
git add packages/forthaven_core/lib/src/vault/vault_reader.dart \
        packages/forthaven_core/lib/forthaven_core.dart \
        packages/forthaven_core/test/vault/vault_reader_test.dart
git commit -m "feat(vault): add VaultReader parsing .haven bytes"
```

---

## Task 12: Round-trip / tamper / downgrade / wrong-passphrase tests + golden file

**Files:**
- Create: `packages/forthaven_core/test/vault/vault_roundtrip_test.dart`
- Create: `packages/forthaven_core/test/vault/vault_tamper_test.dart`
- Create: `packages/forthaven_core/test/vault/vault_downgrade_test.dart`
- Create: `packages/forthaven_core/test/vault/vault_wrong_passphrase_test.dart`
- Create: `packages/forthaven_core/test/vault/golden/vault_v1_canonical.haven`
- Create: `packages/forthaven_core/test/vault/golden/README.md`
- Create: `packages/forthaven_core/test/vault/golden/regenerate.dart`

- [ ] **Step 1: Write the round-trip test**

Create `packages/forthaven_core/test/vault/vault_roundtrip_test.dart`:

```dart
import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

Vault _vaultWith(List<Entry> entries) => Vault(
      schemaVersion: 1,
      vaultId: 'vid',
      createdAt: DateTime.utc(2026, 4, 24, 12),
      updatedAt: DateTime.utc(2026, 4, 24, 13),
      entries: entries,
      tags: const [],
      relations: const [],
      deletedTombstones: const [],
      settings: Settings.defaults,
    );

Entry _entry(String id, EntryKind kind, Map<String, Object?> data, {String title = 'item'}) =>
    Entry(
      id: id,
      title: title,
      kind: kind,
      tagIds: const [],
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
      version: 1,
      data: data,
    );

void main() {
  group('Vault round-trip via .haven', () {
    Future<void> roundtrip(Vault v, {String pwd = 'hunter2'}) async {
      final passphrase = SecureBytes.fromList(pwd.codeUnits);
      final bytes = await VaultWriter().encode(
        vault: v,
        passphrase: passphrase,
        params: Argon2idParams.fast(),
      );
      final back = await VaultReader().decode(
        bytes: bytes,
        passphrase: SecureBytes.fromList(pwd.codeUnits),
      );
      expect(back, equals(v));
      passphrase.dispose();
    }

    test('empty vault', () async {
      await roundtrip(_vaultWith(const []));
    });

    test('one entry of every EntryKind', () async {
      final entries = <Entry>[
        _entry('1', EntryKind.password, const {'username': 'u', 'password': 'p'}),
        _entry('2', EntryKind.secureNote, const {'content': '# note'}),
        _entry('3', EntryKind.identity,
            const {'full_name': 'A B', 'phones': <String>[], 'emails': <String>[], 'addresses': <Map<String, String>>[]}),
        _entry('4', EntryKind.card,
            const {'holder': 'A', 'number': '4111', 'expiry': '12/30', 'cvv': '000'}),
        _entry('5', EntryKind.sshKey,
            const {'algorithm': 'ed25519', 'private_key_pem': '---', 'public_key': 'ssh-ed25519 AAA', 'hosts': <String>[]}),
        _entry('6', EntryKind.totp,
            const {'issuer': 'X', 'account': 'a', 'secret_base32': 'JBSW', 'digits': 6, 'period': 30, 'algorithm': 'SHA1'}),
        _entry('7', EntryKind.fileBlob,
            const {'filename': 'a.txt', 'mime': 'text/plain', 'bytes_b64': '', 'sha256': ''}),
        _entry('8', EntryKind.custom, const {'fields': <Map<String, Object?>>[]}),
      ];
      await roundtrip(_vaultWith(entries));
    });

    test('100 entries', () async {
      final entries = [
        for (var i = 0; i < 100; i++)
          _entry('e$i', EntryKind.password,
              {'username': 'u$i', 'password': 'p$i'}, title: 'item $i'),
      ];
      await roundtrip(_vaultWith(entries));
    });

    test('unicode and emoji titles', () async {
      final entries = [
        _entry('u1', EntryKind.secureNote, const {'content': 'caffè ☕'}, title: '📓 Diario'),
        _entry('u2', EntryKind.secureNote, const {'content': '日本語'}, title: 'メモ'),
      ];
      await roundtrip(_vaultWith(entries));
    });
  });
}
```

- [ ] **Step 2: Write the tamper test**

Create `packages/forthaven_core/test/vault/vault_tamper_test.dart`:

```dart
import 'dart:typed_data';

import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

Future<Uint8List> _seal() async {
  final v = Vault.emptyAt(DateTime.utc(2026, 4, 24, 12), vaultId: 'vid');
  final pwd = SecureBytes.fromList('hunter2'.codeUnits);
  final out = await VaultWriter().encode(
    vault: v,
    passphrase: pwd,
    params: Argon2idParams.fast(),
  );
  pwd.dispose();
  return out;
}

void main() {
  group('Tamper detection', () {
    Future<void> expectTamperFails(int offset, {Type? throwsType}) async {
      final bytes = await _seal();
      bytes[offset] ^= 0x01;
      try {
        await VaultReader().decode(
          bytes: bytes,
          passphrase: SecureBytes.fromList('hunter2'.codeUnits),
        );
        fail('decoding tampered bytes did not throw (offset=$offset)');
      } on InvalidVaultFormatException {
        // ok
      } on UnsupportedFormatVersionException {
        // ok
      } on WrongPassphraseException {
        // ok — AAD or AEAD failure
      } catch (e) {
        fail('Unexpected exception type: ${e.runtimeType}');
      }
    }

    test('flipping any byte in MAGIC fails', () async {
      for (var i = 0; i < VaultFormat.magicLength; i++) {
        await expectTamperFails(VaultFormat.magicOffset + i);
      }
    });

    test('flipping FORMAT_VER bytes fails', () async {
      for (var i = 0; i < VaultFormat.formatVerLength; i++) {
        await expectTamperFails(VaultFormat.formatVerOffset + i);
      }
    });

    test('flipping a KDF_PARAMS byte fails', () async {
      await expectTamperFails(VaultFormat.kdfParamsOffset);
      await expectTamperFails(
          VaultFormat.kdfParamsOffset + VaultFormat.kdfParamsLength - 1);
    });

    test('flipping a SALT byte fails', () async {
      await expectTamperFails(VaultFormat.saltOffset);
      await expectTamperFails(
          VaultFormat.saltOffset + VaultFormat.saltLength - 1);
    });

    test('flipping a NONCE byte fails', () async {
      await expectTamperFails(VaultFormat.nonceOffset);
      await expectTamperFails(
          VaultFormat.nonceOffset + VaultFormat.nonceLength - 1);
    });

    test('flipping a CIPHERTEXT_LEN byte fails', () async {
      await expectTamperFails(VaultFormat.ciphertextLenOffset);
    });

    test('flipping a ciphertext byte fails', () async {
      final bytes = await _seal();
      bytes[VaultFormat.headerLength] ^= 0x01;
      expect(
        () => VaultReader().decode(
          bytes: bytes,
          passphrase: SecureBytes.fromList('hunter2'.codeUnits),
        ),
        throwsA(isA<WrongPassphraseException>()),
      );
    });

    test('flipping a TAG byte fails', () async {
      final bytes = await _seal();
      bytes[bytes.length - 1] ^= 0x01;
      expect(
        () => VaultReader().decode(
          bytes: bytes,
          passphrase: SecureBytes.fromList('hunter2'.codeUnits),
        ),
        throwsA(isA<WrongPassphraseException>()),
      );
    });
  });
}
```

- [ ] **Step 3: Write the downgrade test**

Create `packages/forthaven_core/test/vault/vault_downgrade_test.dart`:

```dart
import 'dart:typed_data';

import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

void main() {
  group('Downgrade / unsupported version', () {
    test('FORMAT_VER=0 is rejected', () async {
      final v = Vault.emptyAt(DateTime.utc(2026), vaultId: 'x');
      final pwd = SecureBytes.fromList('p'.codeUnits);
      final bytes = await VaultWriter().encode(
        vault: v,
        passphrase: pwd,
        params: Argon2idParams.fast(),
      );
      ByteData.sublistView(bytes, VaultFormat.formatVerOffset).setUint16(0, 0);
      expect(
        () => VaultReader().decode(
          bytes: bytes,
          passphrase: SecureBytes.fromList('p'.codeUnits),
        ),
        throwsA(isA<UnsupportedFormatVersionException>()),
      );
      pwd.dispose();
    });

    test('FORMAT_VER=999 is rejected', () async {
      final v = Vault.emptyAt(DateTime.utc(2026), vaultId: 'x');
      final pwd = SecureBytes.fromList('p'.codeUnits);
      final bytes = await VaultWriter().encode(
        vault: v,
        passphrase: pwd,
        params: Argon2idParams.fast(),
      );
      ByteData.sublistView(bytes, VaultFormat.formatVerOffset)
          .setUint16(0, 999);
      expect(
        () => VaultReader().decode(
          bytes: bytes,
          passphrase: SecureBytes.fromList('p'.codeUnits),
        ),
        throwsA(isA<UnsupportedFormatVersionException>()),
      );
      pwd.dispose();
    });
  });
}
```

- [ ] **Step 4: Write the wrong-passphrase test**

Create `packages/forthaven_core/test/vault/vault_wrong_passphrase_test.dart`:

```dart
import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

void main() {
  group('Wrong passphrase', () {
    test('throws WrongPassphraseException with no info-leaking message',
        () async {
      final v = Vault.emptyAt(DateTime.utc(2026), vaultId: 'x');
      final pwd = SecureBytes.fromList('correct'.codeUnits);
      final bytes = await VaultWriter().encode(
        vault: v,
        passphrase: pwd,
        params: Argon2idParams.fast(),
      );
      pwd.dispose();

      try {
        await VaultReader().decode(
          bytes: bytes,
          passphrase: SecureBytes.fromList('wrong'.codeUnits),
        );
        fail('expected WrongPassphraseException');
      } on WrongPassphraseException catch (e) {
        final s = e.toString();
        expect(s.contains('correct'), isFalse,
            reason: 'message must not echo correct passphrase');
        expect(s.contains('wrong'), isFalse,
            reason: 'message must not echo provided passphrase');
        expect(s.contains('key'), isFalse,
            reason: 'message must not mention internal key material');
      }
    });
  });
}
```

- [ ] **Step 5: Generate the golden file**

Create the helper `packages/forthaven_core/test/vault/golden/regenerate.dart`:

```dart
// Run with: dart run packages/forthaven_core/test/vault/golden/regenerate.dart
//
// Re-creates `vault_v1_canonical.haven` from the canonical fixture
// using a deterministic Random for salt and nonce. Commit the
// regenerated binary alongside any change to the fixture.

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:forthaven_core/forthaven_core.dart';

Future<void> main() async {
  final v = canonicalVault();
  final pwd = SecureBytes.fromList('canonical-passphrase'.codeUnits);
  final writer = VaultWriter(random: Random(42));
  final bytes = await writer.encode(
    vault: v,
    passphrase: pwd,
    params: Argon2idParams.fast(),
  );
  pwd.dispose();
  final out = File(
    'packages/forthaven_core/test/vault/golden/vault_v1_canonical.haven',
  );
  await out.writeAsBytes(bytes, flush: true);
  // Print byte length to confirm the run; this script is dev-only.
  // ignore: avoid_print
  print('wrote ${bytes.length} bytes to ${out.path}');
}

Vault canonicalVault() => Vault(
      schemaVersion: 1,
      vaultId: 'canonical',
      createdAt: DateTime.utc(2026, 4, 24, 12),
      updatedAt: DateTime.utc(2026, 4, 24, 13),
      entries: [
        Entry(
          id: 'e1',
          title: 'GitHub',
          kind: EntryKind.password,
          tagIds: const ['t_dev'],
          createdAt: DateTime.utc(2026, 4, 24, 12),
          updatedAt: DateTime.utc(2026, 4, 24, 12),
          version: 1,
          data: const {
            'username': 'alice',
            'password': 'p4ssw0rd',
            'url': 'https://github.com',
          },
        ),
      ],
      tags: const [Tag(id: 't_dev', name: 'dev', color: '#8AB4FF')],
      relations: const [],
      deletedTombstones: const [],
      settings: Settings.defaults,
    );
```

> Note: this script imports `dart:io`, but **lives under `test/`**, not
> under `lib/`. The pure-Dart constraint applies to `lib/`; tests and
> dev tooling may use `dart:io`.

Generate the golden:

Run: `dart run packages/forthaven_core/test/vault/golden/regenerate.dart`
Expected: `wrote NNN bytes to ...vault_v1_canonical.haven`

Add a README so the file's purpose is explicit. Create
`packages/forthaven_core/test/vault/golden/README.md`:

```markdown
# Golden vault fixtures

`vault_v1_canonical.haven` is a frozen `.haven` v1 binary produced by
`regenerate.dart` with a deterministic `Random(42)`. It is read by
`vault_roundtrip_test.dart` (the "golden round-trip" test) to detect
accidental changes to the file format.

If a change to the file format is intentional, regenerate the file:

    dart run packages/forthaven_core/test/vault/golden/regenerate.dart

and commit both the binary and the test update.
```

- [ ] **Step 6: Add the golden round-trip test**

Append to `packages/forthaven_core/test/vault/vault_roundtrip_test.dart`
inside `void main()`:

```dart
group('Golden file', () {
  test('vault_v1_canonical.haven decodes to the canonical Vault', () async {
    final file = File(
      'packages/forthaven_core/test/vault/golden/vault_v1_canonical.haven',
    );
    final bytes = await file.readAsBytes();
    final back = await VaultReader().decode(
      bytes: bytes,
      passphrase: SecureBytes.fromList('canonical-passphrase'.codeUnits),
    );
    final expected = canonicalVault();
    expect(back, equals(expected));
  });
});
```

Add the imports at the top of the file:

```dart
import 'dart:io';

import 'golden/regenerate.dart' show canonicalVault;
```

- [ ] **Step 7: Run all vault tests**

Run: `dart test packages/forthaven_core/test/vault/`
Expected: all tests pass (round-trip, tamper, downgrade, wrong passphrase, golden).

- [ ] **Step 8: Run the full test suite + analyzer**

Run: `dart test`  (in `packages/forthaven_core/`)
Run: `dart analyze --fatal-infos`
Expected: all green; analyzer reports no issues.

- [ ] **Step 9: Commit**

```bash
git add packages/forthaven_core/test/vault/
git commit -m "test(vault): add roundtrip, tamper, downgrade, wrong-passphrase tests + golden file"
```

---

## Task 13: Argon2 calibration benchmark script

**Files:**
- Create: `scripts/bench_argon2.dart`

- [ ] **Step 1: Write the script**

Create `scripts/bench_argon2.dart`:

```dart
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
  return '$label  m=${p.memoryKiB} KiB  t=${p.iterations}  p=${p.parallelism}  '
      '→ min=${s.minMs} ms  median=${s.medianMs} ms  max=${s.maxMs} ms';
}

Future<void> main() async {
  // ignore: avoid_print
  print('forthaven Argon2id benchmark (pure-Dart, 3 runs each preset)');
  // ignore: avoid_print
  print('Note: cryptography_flutter (FFI) at app layer is ~50–100x faster.');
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
    print('Production parameters are within the 500–1500 ms target band.');
  }
}
```

- [ ] **Step 2: Run the benchmark**

Run: `dart run scripts/bench_argon2.dart`
Expected: prints three preset timings and a suggestion line. The full
run may take 1–3 minutes (production preset dominates).

Save the produced output verbatim — it is one of the M1 deliverables to
present to the user.

- [ ] **Step 3: Commit**

```bash
git add scripts/bench_argon2.dart
git commit -m "chore(scripts): add Argon2 calibration benchmark"
```

---

## Task 14: GitHub Actions CI workflow + coverage gate

**Files:**
- Create: `.github/workflows/ci.yml`
- Create: `.github/workflows/slow-tests.yml`
- Create: `.github/scripts/check_coverage.dart`

- [ ] **Step 1: Write the coverage gate script**

Create `.github/scripts/check_coverage.dart`:

```dart
// Reads an LCOV file and asserts that line coverage on a list of
// source-path prefixes meets a threshold.
//
// Usage:
//   dart run .github/scripts/check_coverage.dart <lcov-file> <threshold> <prefix>...
//
// Exits 0 on pass, 1 on any prefix below the threshold.

import 'dart:io';

void main(List<String> args) {
  if (args.length < 3) {
    stderr.writeln(
      'usage: check_coverage <lcov-file> <threshold> <prefix>...',
    );
    exit(2);
  }
  final lcovPath = args[0];
  final threshold = double.parse(args[1]);
  final prefixes = args.sublist(2);

  final lines = File(lcovPath).readAsLinesSync();

  final found = <int, _FileCoverage>{};
  String? currentFile;
  int currentLines = 0;
  int currentHits = 0;

  void flush() {
    if (currentFile != null) {
      found[found.length] = _FileCoverage(currentFile!, currentLines, currentHits);
    }
    currentFile = null;
    currentLines = 0;
    currentHits = 0;
  }

  for (final raw in lines) {
    if (raw.startsWith('SF:')) {
      currentFile = raw.substring(3).replaceAll('\\', '/');
    } else if (raw.startsWith('DA:')) {
      final parts = raw.substring(3).split(',');
      currentLines += 1;
      if (int.parse(parts[1]) > 0) currentHits += 1;
    } else if (raw.startsWith('end_of_record')) {
      flush();
    }
  }
  flush();

  var pass = true;
  for (final prefix in prefixes) {
    var totalLines = 0;
    var totalHits = 0;
    for (final entry in found.values) {
      if (entry.file.contains(prefix)) {
        totalLines += entry.lines;
        totalHits += entry.hits;
      }
    }
    if (totalLines == 0) {
      stderr.writeln('NO COVERAGE DATA matched prefix "$prefix"');
      pass = false;
      continue;
    }
    final pct = totalHits * 100.0 / totalLines;
    final ok = pct >= threshold;
    stdout.writeln(
      '${ok ? 'PASS' : 'FAIL'}  $prefix  '
      '${pct.toStringAsFixed(2)}%  ($totalHits / $totalLines lines, '
      'threshold ${threshold.toStringAsFixed(1)}%)',
    );
    if (!ok) pass = false;
  }
  exit(pass ? 0 : 1);
}

class _FileCoverage {
  _FileCoverage(this.file, this.lines, this.hits);
  final String file;
  final int lines;
  final int hits;
}
```

- [ ] **Step 2: Write the main CI workflow**

Create `.github/workflows/ci.yml`:

```yaml
name: ci

on:
  push:
    branches: [develop, main]
  pull_request:

jobs:
  check:
    runs-on: ubuntu-latest

    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Setup Dart
        uses: dart-lang/setup-dart@v1
        with:
          sdk: stable

      - name: Resolve workspace
        run: dart pub get

      - name: Format check
        run: dart format --output=none --set-exit-if-changed .

      - name: Static analysis
        run: dart analyze --fatal-infos

      - name: No-print lint (forthaven_core/lib)
        run: |
          if grep -rnE "\b(print|debugPrint)\(" packages/forthaven_core/lib; then
            echo "::error::Sensitive logging primitive found in forthaven_core/lib"
            exit 1
          fi

      - name: Run tests with coverage
        working-directory: packages/forthaven_core
        run: dart test --coverage=coverage

      - name: Activate coverage tool
        run: dart pub global activate coverage

      - name: Format coverage to lcov
        working-directory: packages/forthaven_core
        run: |
          dart pub global run coverage:format_coverage \
            --lcov \
            --in=coverage \
            --out=coverage/lcov.info \
            --packages=.dart_tool/package_config.json \
            --report-on=lib

      - name: Coverage gate (≥90% on crypto/ and vault/)
        run: |
          dart run .github/scripts/check_coverage.dart \
            packages/forthaven_core/coverage/lcov.info \
            90.0 \
            lib/src/crypto/ \
            lib/src/vault/

      - name: Upload coverage
        uses: actions/upload-artifact@v4
        with:
          name: lcov
          path: packages/forthaven_core/coverage/lcov.info
```

- [ ] **Step 3: Write the slow-tests workflow**

Create `.github/workflows/slow-tests.yml`:

```yaml
name: slow-tests

on:
  workflow_dispatch:

jobs:
  slow:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: dart-lang/setup-dart@v1
        with:
          sdk: stable
      - run: dart pub get
      - working-directory: packages/forthaven_core
        run: dart test --tags slow
```

- [ ] **Step 4: Verify the coverage gate locally**

Run (in `packages/forthaven_core/`):
```bash
dart test --coverage=coverage
dart pub global activate coverage
dart pub global run coverage:format_coverage \
  --lcov \
  --in=coverage \
  --out=coverage/lcov.info \
  --packages=.dart_tool/package_config.json \
  --report-on=lib
```

Then from workspace root:
```bash
dart run .github/scripts/check_coverage.dart \
  packages/forthaven_core/coverage/lcov.info \
  90.0 \
  lib/src/crypto/ \
  lib/src/vault/
```

Expected: both prefixes report `PASS` with ≥90% coverage. Save the
output to present to the user.

If a prefix reports `FAIL`, identify uncovered lines (open `lcov.info`,
look for `DA:N,0` entries under the relevant `SF:` blocks) and add the
missing tests in a follow-up step before continuing. Do not lower the
threshold.

- [ ] **Step 5: Commit**

```bash
git add .github/
git commit -m "chore(ci): add GitHub Actions workflow with analyze, test, coverage, no-print lint"
```

---

## Task 15: README for `forthaven_core`

**Files:**
- Create: `packages/forthaven_core/README.md`
- Modify: `README.md` (workspace root) — minor update

- [ ] **Step 1: Write the package README**

Create `packages/forthaven_core/README.md`:

```markdown
# forthaven_core

Pure-Dart core of [forthaven](../../README.md): cryptography wrappers,
`.haven` v1 file format codec, and data model. Zero Flutter, zero
`dart:io`, zero network dependencies.

## Quick start

```dart
import 'dart:typed_data';
import 'package:forthaven_core/forthaven_core.dart';

Future<void> main() async {
  final vault = Vault.emptyAt(DateTime.now().toUtc(), vaultId: 'my-vault');
  final passphrase = SecureBytes.fromList('correct horse battery staple'.codeUnits);

  final bytes = await VaultWriter().encode(
    vault: vault,
    passphrase: passphrase,
    params: Argon2idParams.production(),
  );
  // bytes is a complete .haven file payload — write it wherever you want.

  final back = await VaultReader().decode(
    bytes: bytes,
    passphrase: SecureBytes.fromList(passphrase.bytes),
  );
  passphrase.dispose();
  assert(back == vault);
}
```

## Public API

- **Crypto.** `SecureBytes` (auto-zeroing buffer), `Argon2id` /
  `Argon2idParams` (KDF), `XChaCha20Poly1305` (AEAD), `Hkdf`
  (RFC 5869).
- **Vault format.** `VaultWriter`, `VaultReader`, `VaultFormat`
  constants, `VaultCodec` (deterministic JSON), exceptions
  (`WrongPassphraseException`, `UnsupportedFormatVersionException`,
  `InvalidVaultFormatException`).
- **Model.** `Vault`, `Entry`, `EntryKind`, `Tag`, `Relation`,
  `RelationKind`, `Tombstone`, `Settings`, `PasswordPolicy`.

The output of `VaultWriter.encode` is a `Uint8List`; file I/O is the
caller's responsibility (deferred to the app layer in M2/M3 where
`dart:io` is available, with atomic write).

## Tests

```bash
dart test                  # default suite (Argon2 fast params)
dart test --tags slow      # vector validation at production parameters
```

Coverage gate is enforced in CI at ≥90% on `lib/src/crypto/` and
`lib/src/vault/`.

## Benchmark

```bash
dart run scripts/bench_argon2.dart
```

Reports min/median/max per Argon2id preset on the current device. Used
to calibrate per-device parameters per the design doc §4.3 (target
median ≤ 1.5 s on the production preset). Pure-Dart timings are
pessimistic; the Flutter app enables `cryptography_flutter` (FFI) for a
~50–100× speedup behind the same API.

## File format

`.haven` v1 layout, key derivation, and AAD binding rules are
documented in
[`docs/superpowers/specs/2026-04-24-m1-crypto-foundation-design.md`](../../docs/superpowers/specs/2026-04-24-m1-crypto-foundation-design.md).
The decision to omit a separate `HEADER_HMAC` (v1) is recorded in
[`DECISIONS/0001-omit-header-hmac.md`](../../DECISIONS/0001-omit-header-hmac.md).
```

- [ ] **Step 2: Update the root README**

Modify `README.md` at the workspace root, replacing its contents with:

```markdown
# forthaven

Forthaven, un vault personale cifrato cross-platform local-first.

## Stato

Milestone M1 (crypto foundation) — completata.
Vedi `docs/superpowers/specs/` per le specifiche e
`docs/superpowers/plans/` per i piani di implementazione.

## Workspace

- `packages/forthaven_core/` — core pure-Dart (crypto, vault format, model).
  Vedi [packages/forthaven_core/README.md](packages/forthaven_core/README.md).
- `scripts/bench_argon2.dart` — benchmark di calibrazione Argon2id.
- `DECISIONS/` — Architecture Decision Records.

## Comandi principali

```bash
dart pub get                                  # risolve il workspace
dart analyze --fatal-infos                    # analisi statica
dart test                                     # test (default suite)
dart test --tags slow                         # test con parametri Argon2 di produzione
dart run scripts/bench_argon2.dart            # benchmark Argon2
```
```

- [ ] **Step 3: Verify**

Run: `dart analyze --fatal-infos`
Expected: `No issues found!`

- [ ] **Step 4: Commit**

```bash
git add packages/forthaven_core/README.md README.md
git commit -m "docs(core): add forthaven_core README with usage paragraph"
```

---

## Task 16: Final verification + reporting

This task is verification-only — no commits unless something is broken.

- [ ] **Step 1: Run the full default test suite**

Run: `dart test`  (in `packages/forthaven_core/`)
Expected: every test passes; `argon2id_slow_test` shows as skipped due
to the `slow` tag.

- [ ] **Step 2: Run the slow suite**

Run: `dart test --tags slow`  (in `packages/forthaven_core/`)
Expected: production-parameter Argon2id vector test passes.

- [ ] **Step 3: Re-run analyzer and format check**

Run: `dart analyze --fatal-infos`
Expected: `No issues found!`

Run: `dart format --output=none --set-exit-if-changed .`
Expected: no formatting changes required.

- [ ] **Step 4: Re-run coverage gate**

```bash
cd packages/forthaven_core
rm -rf coverage
dart test --coverage=coverage
dart pub global run coverage:format_coverage \
  --lcov \
  --in=coverage \
  --out=coverage/lcov.info \
  --packages=.dart_tool/package_config.json \
  --report-on=lib
cd ../..
dart run .github/scripts/check_coverage.dart \
  packages/forthaven_core/coverage/lcov.info \
  90.0 \
  lib/src/crypto/ \
  lib/src/vault/
```

Expected: both prefixes `PASS` ≥90%. Capture this output for the user.

- [ ] **Step 5: Re-run the benchmark**

Run: `dart run scripts/bench_argon2.dart`
Expected: prints min/median/max per preset. Capture the full output.

- [ ] **Step 6: Verify no `TODO` strings in code**

Run: `grep -rn "TODO" packages/forthaven_core/lib scripts .github`
Expected: no matches.

- [ ] **Step 7: Verify no `print` / `debugPrint` in core lib**

Run: `grep -rnE "\b(print|debugPrint)\(" packages/forthaven_core/lib`
Expected: no matches.

- [ ] **Step 8: Verify ADR is in `accepted` state**

Run: `grep -n '^Status:' DECISIONS/0001-omit-header-hmac.md`
Expected: `Status: accepted`

- [ ] **Step 9: Verify git log shows all 15 commits in order**

Run: `git log --oneline develop ^origin/develop`
Expected: 15 commits since branching, in the order specified by Tasks
1–15.

- [ ] **Step 10: Report to user**

Compose the M1 completion report containing:
1. Coverage report output from Step 4 (`PASS` lines for both prefixes).
2. Benchmark output from Step 5 (full text).
3. List of ADRs created: `0001-omit-header-hmac.md` (status:
   `accepted`).
4. Commit list from Step 9.
5. Explicit reminder that **M2 must not start without user approval.**

Do not push; do not start M2.

---

## Self-review

Spec coverage check (mapping spec sections → tasks):

- §1 scope: covered by Tasks 1–15 collectively.
- §2.1 core operates on bytes: Tasks 10, 11 (no `dart:io` in `lib/`).
- §2.2 cryptography_flutter not in core: Task 1 pubspec lists only
  `cryptography`, not `cryptography_flutter`.
- §2.3 test parameter strategy: Task 4 (`fast()`, `slow` tag, dart_test.yaml).
- §2.4 ADR 0001: Task 2.
- §2.5 Pub Workspaces: Task 1.
- §2.6 commit policy: applied across every task.
- §3 layout: Tasks 1, 14, 15 + per-component creates throughout.
- §4 public API: Tasks 3 (SecureBytes), 4 (Argon2id), 5 (XChaCha20),
  6 (HKDF), 9 (vault constants/exceptions), 10 (Writer), 11 (Reader),
  7 (model).
- §5 file format v1: Task 9 (constants), Task 10 (writer build), Task 11
  (reader parse), Task 12 (tamper / downgrade across every region).
- §6 deterministic JSON: Task 8.
- §7 test plan: Tasks 3–12, plus Task 14 coverage gate, plus Task 16
  verification.
- §8 bench: Task 13.
- §9 CI: Task 14.
- §10 ADR: Task 2.
- §11 commit sequence: each task ends with the corresponding commit.
- §12 DoD: Task 16.

No placeholders, no `TBD`, no "implement appropriate validation"
hand-wavery. Each test step contains the actual test code; each
implementation step contains the actual implementation; each command
specifies the expected output.

Type / signature consistency: `Argon2idParams` (memoryKiB / iterations
/ parallelism / hashLength) is consistent across Tasks 4, 10, 11, 13.
`SecureBytes.bytes` is the live buffer everywhere. `VaultFormat.*`
constants are introduced in Task 9 and consumed unchanged in Tasks 10,
11, 12. Exception types `WrongPassphraseException`,
`UnsupportedFormatVersionException`, `InvalidVaultFormatException`
introduced in Task 9 and used in Tasks 11, 12 with matching matchers.
