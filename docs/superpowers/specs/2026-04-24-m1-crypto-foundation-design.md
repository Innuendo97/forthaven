# M1 — Crypto foundation design

Date: 2026-04-24
Milestone: M1 (per FORTHAVEN_DESIGN.md §8)
Status: approved

## 1. Scope

Bootstrap the Flutter monorepo workspace and deliver the pure-Dart `forthaven_core` package containing the cryptographic primitives, the `.haven` file format codec, and the data model. No UI, no Flutter app, no platform channels.

### 1.1 In scope (M1)

- Pub Workspaces root in `forthaven/`.
- Package `packages/forthaven_core/` (pure Dart, no Flutter deps).
- Crypto wrappers: `SecureBytes`, `Argon2id`, `XChaCha20-Poly1305`, `Hkdf`.
- File format v1: `VaultWriter`, `VaultReader`, deterministic JSON codec.
- Data model: `Vault`, `Entry`, `EntryKind`, `Tag`, `Relation`, `Tombstone`, `Settings`, `PasswordPolicy`.
- Tests with coverage ≥ 90% on `crypto/` and `vault/`.
- Argon2id calibration benchmark script.
- GitHub Actions CI: analyze, test, coverage, no-print grep.
- ADR 0001: omit `HEADER_HMAC` from file format v1.
- README for `forthaven_core`.

### 1.2 Out of scope (deferred)

| Item | Defer to | Reason |
|---|---|---|
| zstd compression of payload | M2 | M2 deliverable in §8 |
| Atomic file write (tempfile + fsync + rename) | M2 / app layer | Requires `dart:io`; core is pure Dart |
| Merge / tombstone reconciliation logic | M2 | Only data classes in M1 |
| `forthaven_platform/` | M3+ | Platform channels not needed yet |
| `forthaven_ui/` | M3+ | UI not needed yet |
| Flutter app (`lib/`, `main.dart`) | M3 | M3 deliverable in §8 |
| QR Bridge (`qr_bridge/`) | M7 | M7 deliverable in §8 |
| `cryptography_flutter` FFI binding | M3 (app layer) | Cannot live in pure-Dart core |

## 2. Architectural decisions

### 2.1 Core operates on bytes, not files

`VaultWriter.encode(...) → Uint8List` and `VaultReader.decode(bytes, ...) → Vault`. File I/O happens at the app layer in M3 where `dart:io` is available. Rationale: §7 mandates `forthaven_core` is pure Dart with no `dart:io`, and §7 explicitly cites CLI/server/benchmark reuse as the reason. Atomic write (§4.4) is a M2 deliverable, also app-layer.

### 2.2 `cryptography_flutter` not in core

`forthaven_core` depends only on `package:cryptography` (pure Dart). The Flutter app added in M3 will depend on `cryptography_flutter` and call `FlutterCryptography.enable()` at startup, which transparently substitutes native FFI implementations behind the same `package:cryptography` API. Pure-Dart Argon2id is ~50–100× slower than the FFI version; this is accepted for M1 because M1 has no Flutter app.

### 2.3 Test parameter strategy

Default `dart test` uses `Argon2idParams.fast()` (m=8 MiB, t=1, p=1) for performance. A separate test marked `@Tags(['slow'])` validates the RFC 9106 vector at production parameters and runs only via `dart test --tags slow` (CI nightly / on demand). Bench script always uses production parameters.

### 2.4 HEADER_HMAC omitted (ADR 0001)

The header is bound as AAD by XChaCha20-Poly1305, making the separate `HEADER_HMAC` field redundant (per the note in §4.1). Omitted in file format `FORMAT_VER = 1`. Documented in `DECISIONS/0001-omit-header-hmac.md`. A future format that reintroduces an HMAC will use `FORMAT_VER ≥ 2`.

### 2.5 Monorepo tooling: Pub Workspaces (Dart 3.5+)

Root `pubspec.yaml` declares `workspace: [packages/forthaven_core]`. Package `pubspec.yaml` declares `resolution: workspace`. Single `dart pub get` from root resolves the entire workspace. No external orchestrator (no Melos).

### 2.6 Branch and commit strategy

Direct commits on `develop`. Atomic commits per task (one logical change each). Conventional commits in English. No `git push` without explicit user request. No `--amend`, no `rebase -i`. Each commit must pass `dart analyze --fatal-infos` and `dart test`.

## 3. Repository layout

```
forthaven/
├── pubspec.yaml                          # Pub Workspaces root
├── analysis_options.yaml                 # very_good_analysis (root)
├── README.md                             # existing, updated
├── LICENSE                               # existing
├── DECISIONS/
│   └── 0001-omit-header-hmac.md
├── docs/
│   └── superpowers/specs/
│       └── 2026-04-24-m1-crypto-foundation-design.md
├── scripts/
│   └── bench_argon2.dart
├── .github/
│   └── workflows/
│       └── ci.yml
└── packages/
    └── forthaven_core/
        ├── pubspec.yaml                  # resolution: workspace
        ├── analysis_options.yaml
        ├── README.md
        ├── lib/
        │   ├── forthaven_core.dart       # public API barrel
        │   └── src/
        │       ├── crypto/
        │       │   ├── secure_bytes.dart
        │       │   ├── argon2id.dart
        │       │   ├── xchacha20_poly1305.dart
        │       │   └── hkdf.dart
        │       ├── vault/
        │       │   ├── vault_format.dart
        │       │   ├── vault_codec.dart
        │       │   ├── vault_writer.dart
        │       │   └── vault_reader.dart
        │       └── model/
        │           ├── entry.dart
        │           ├── entry_kind.dart
        │           ├── vault.dart
        │           ├── relation.dart
        │           ├── tombstone.dart
        │           ├── tag.dart
        │           └── settings.dart
        └── test/
            ├── crypto/
            │   ├── secure_bytes_test.dart
            │   ├── argon2id_test.dart
            │   ├── argon2id_slow_test.dart
            │   ├── xchacha20_poly1305_test.dart
            │   └── hkdf_test.dart
            ├── vault/
            │   ├── vault_codec_test.dart
            │   ├── vault_writer_test.dart
            │   ├── vault_reader_test.dart
            │   ├── vault_roundtrip_test.dart
            │   ├── vault_tamper_test.dart
            │   ├── vault_downgrade_test.dart
            │   ├── vault_wrong_passphrase_test.dart
            │   └── golden/
            │       └── vault_v1_canonical.haven
            └── model/
                ├── entry_test.dart
                └── vault_test.dart
```

## 4. Public API of `forthaven_core`

Exported from `lib/forthaven_core.dart` (barrel file). Internal implementation lives under `lib/src/`.

### 4.1 Crypto

```dart
class SecureBytes {
  factory SecureBytes.allocate(int length);
  factory SecureBytes.fromList(List<int> source);
  Uint8List get bytes;          // throws SecureBytesDisposedError if disposed
  int get length;
  bool get isDisposed;
  void dispose();               // zero-out and mark disposed; idempotent
  // toString / hashCode / == not overridden — leak-prevention
}

class Argon2idParams {
  const Argon2idParams({
    required int memoryKiB,
    required int iterations,
    required int parallelism,
    int hashLength = 32,
  });
  factory Argon2idParams.production();    // m=65536, t=3, p=4
  factory Argon2idParams.mobileLowEnd();  // m=19456, t=2, p=1
  @visibleForTesting factory Argon2idParams.fast(); // m=8192, t=1, p=1
  Uint8List encode();           // 16 bytes: m|t|p|reserved (4 each, BE)
  static Argon2idParams decode(Uint8List bytes);
}

class Argon2id {
  Future<SecureBytes> deriveKey({
    required SecureBytes password,
    required Uint8List salt,
    required Argon2idParams params,
  });
}

class Hkdf {
  static Future<Uint8List> deriveSha256({
    required SecureBytes ikm,
    required Uint8List salt,
    required Uint8List info,
    int length = 32,
  });
}

class XChaCha20Poly1305 {
  Future<Uint8List> encrypt({
    required SecureBytes key,
    required Uint8List nonce,        // 24 bytes
    required Uint8List plaintext,
    required Uint8List aad,
  }); // returns ciphertext || tag

  Future<Uint8List> decrypt({
    required SecureBytes key,
    required Uint8List nonce,
    required Uint8List ciphertextWithTag,
    required Uint8List aad,
  }); // throws InvalidMacException on auth failure
}
```

### 4.2 Vault

```dart
class VaultWriter {
  Future<Uint8List> encode({
    required Vault vault,
    required SecureBytes passphrase,
    required Argon2idParams params,
  });
}

class VaultReader {
  Future<Vault> decode({
    required Uint8List bytes,
    required SecureBytes passphrase,
  });
  // throws WrongPassphraseException, UnsupportedFormatVersionException, InvalidVaultFormatException
}
```

### 4.3 Model

Exported: `Vault`, `Entry`, `EntryKind` (enum: `password`, `secureNote`, `identity`, `card`, `sshKey`, `totp`, `fileBlob`, `custom`), `Tag`, `Relation`, `RelationKind` (enum: `linked`, `derived`, `alias`), `Tombstone`, `Settings`, `PasswordPolicy`.

`Entry.data` is `Map<String, Object?>` (typed accessors per kind to be added in M4).

### 4.4 Exceptions

- `SecureBytesDisposedError extends StateError`
- `WrongPassphraseException implements Exception`
- `UnsupportedFormatVersionException implements Exception`
- `InvalidVaultFormatException implements FormatException`

`InvalidMacException` from `package:cryptography` is caught inside `VaultReader.decode` and rewrapped as `WrongPassphraseException` (no leak of which auth check failed).

## 5. File format `.haven` v1

```
Offset  Size  Field           Value
0       8     MAGIC           "FORTHVEN" (ASCII bytes)
8       2     FORMAT_VER      uint16 BE = 0x0001
10      1     KDF_ID          0x01 (Argon2id)
11      16    KDF_PARAMS      m|t|p|reserved (4 bytes BE each)
27      32    SALT            random CSPRNG
59      1     AEAD_ID         0x01 (XChaCha20-Poly1305)
60      24    NONCE           random CSPRNG (XChaCha20)
84      8     CIPHERTEXT_LEN  uint64 BE
92      N     CIPHERTEXT      AEAD output (excludes tag)
92+N    16    TAG             Poly1305

Header total = 92 bytes.
AAD for AEAD = full header bytes [0..91].
```

### 5.1 Key derivation

```
password (UTF-8 NFKC normalized)
  ──Argon2id(salt=SALT, params=KDF_PARAMS)──►  master_key (32 bytes)
  ──HKDF-SHA256(salt=SALT, info="forthaven-data-v1", L=32)──►  data_key (32 bytes)
```

The `bio_wrapping_key` derivation (§4.2) is deferred to M5 (biometric quick-unlock).

### 5.2 Encryption pipeline

1. Serialize `vault` → deterministic JSON (UTF-8, no whitespace, sorted keys recursively).
2. `ciphertext || tag = XChaCha20-Poly1305(data_key, NONCE, plaintext=jsonBytes, aad=header_92_bytes)`.
3. Concatenate header (92 bytes) || ciphertext (N bytes) || tag (16 bytes).
4. Return as `Uint8List`.

### 5.3 Decryption pipeline

1. Verify length ≥ 92 + 16 = 108.
2. Verify MAGIC bytes; otherwise `InvalidVaultFormatException`.
3. Read FORMAT_VER; if not in `{1}`, throw `UnsupportedFormatVersionException`.
4. Read KDF_ID, KDF_PARAMS, SALT, AEAD_ID, NONCE, CIPHERTEXT_LEN. Validate length consistency.
5. Derive `master_key`, then `data_key`.
6. Decrypt; on `InvalidMacException` → `WrongPassphraseException`.
7. UTF-8 decode plaintext → JSON → `Vault.fromJson`.

## 6. Deterministic JSON codec

- Keys sorted alphabetically, recursively at every map level.
- No whitespace.
- UTF-8 output.
- Numbers: integers when representable, otherwise IEEE-754 double round-trip.
- `null` fields **omitted** when the model field is optional (no `"foo": null` noise).
- Iteration order of lists preserved (lists are ordered in our model).

Implementation: custom encoder that walks the tree, sorts map entries, emits via `JsonUtf8Encoder`. Property test: `decode(encode(v)) == v` and `encode(v1)` byte-equal to `encode(v2)` whenever `v1` and `v2` are model-equal.

## 7. Test plan

### 7.1 Suites

| Suite | Command | Purpose |
|---|---|---|
| Default | `dart test` | Fast inner loop, all logic covered with `Argon2idParams.fast()` |
| Slow | `dart test --tags slow` | RFC 9106 vector at production params |
| Coverage | `dart test --coverage=coverage && format_coverage --lcov --in=coverage --out=coverage/lcov.info --packages=.dart_tool/package_config.json --report-on=lib` | Coverage gate ≥90% on `lib/src/crypto/` and `lib/src/vault/` |

### 7.2 Crypto tests

- **`secure_bytes_test`**:
  - Allocate(N), write non-zero pattern, capture buffer reference, dispose, assert all bytes are 0x00.
  - `dispose()` is idempotent.
  - Access after dispose → `SecureBytesDisposedError`.
  - `fromList(source)` copies; mutating `source` does not affect the SecureBytes.
- **`argon2id_test`**:
  - RFC 9106 §5.3 reduced-memory vector → tag byte-equal to the expected 32 bytes.
  - `Argon2idParams.encode()` → `decode()` round-trip.
  - Different salts → different keys.
- **`argon2id_slow_test`** (`@Tags(['slow'])`):
  - Production params (m=64 MiB, t=3, p=4) on a known input → expected tag.
- **`hkdf_test`**:
  - RFC 5869 A.1, A.2, A.3 vectors → expected OKM.
- **`xchacha20_poly1305_test`**:
  - IETF `draft-irtf-cfrg-xchacha-03` §A.3.1 vector.
  - Round-trip with random key/nonce/plaintext/AAD.
  - Tamper: flip one bit in ciphertext / tag / nonce / AAD → `InvalidMacException`.
  - Wrong key → `InvalidMacException`.
  - Empty plaintext, large plaintext (1 MiB).

### 7.3 Vault tests

- **`vault_codec_test`**: deterministic JSON properties (sort, omit-null, UTF-8, byte-equality across model-equal inputs).
- **`vault_writer_test`**: produces output of length `92 + plaintext_len + 16`; header magic correct; FORMAT_VER=1; KDF_PARAMS round-trips.
- **`vault_reader_test`**: rejects short bytes; rejects bad magic; rejects unknown FORMAT_VER.
- **`vault_roundtrip_test`**: matrix of payloads (empty vault, 1 entry, all `EntryKind`s, 100 entries, unicode/emoji titles, small `file_blob` 100 KiB).
- **`vault_tamper_test`**: for each region (magic, format_ver, kdf_params, salt, nonce, ciphertext, tag) flip one bit → expect specific exception (`InvalidVaultFormatException` for structural breaks, `WrongPassphraseException` for auth failures).
- **`vault_downgrade_test`**: FORMAT_VER=0 → `UnsupportedFormatVersionException`. FORMAT_VER=999 → same.
- **`vault_wrong_passphrase_test`**: correct file, wrong passphrase → `WrongPassphraseException`. Exception message contains no information derived from the actual passphrase or key.
- **Golden file**: `golden/vault_v1_canonical.haven` is generated once with a fixed passphrase, fixed salt, fixed nonce (test-only seed), and a canonical Vault. Test deserializes it and asserts the resulting Vault matches the canonical fixture. Locks the format against accidental breakage.

### 7.4 Coverage gate

CI fails if line coverage on `lib/src/crypto/` or `lib/src/vault/` drops below 90%. Computed via `lcov` summary in CI step.

## 8. Bench script

`scripts/bench_argon2.dart` (pure Dart, runnable as `dart run scripts/bench_argon2.dart` from the workspace root).

To make `forthaven_core` importable from the root-level script, the root `pubspec.yaml` is itself a named workspace package (`name: forthaven_workspace`) that declares `forthaven_core` in its `dev_dependencies` with `resolution: workspace`. This is the standard Dart 3.5+ pattern for "root-level scripts in a monorepo".

For each preset (`fast`, `mobileLowEnd`, `production`), measure 3 derivations of a constant 16-byte password with a random salt, report `min / median / max` in ms.

After the production preset, suggest:
- If median > 1500 ms: "Consider lower parameters: m=…, t=…, p=…"
- If median < 500 ms: "You can afford stronger parameters: m=…, t=…, p=…"

Output is plain text only: parameter triples and timings. No password, no key, no salt printed.

README documents that pure-Dart timings are pessimistic vs. `cryptography_flutter` enabled at app level.

## 9. CI workflow `.github/workflows/ci.yml`

Single job `check` on `ubuntu-latest`, triggered on `push` and `pull_request`:

1. `actions/checkout@v4`
2. `dart-lang/setup-dart@v1` (channel: stable)
3. `dart pub get` (workspace root)
4. `dart format --output=none --set-exit-if-changed .`
5. `dart analyze --fatal-infos`
6. **No-print lint**: shell step that runs `! grep -rn -E "\\b(print|debugPrint)\\(" packages/forthaven_core/lib` — fails the job if any match.
7. `dart test --coverage=coverage` in `packages/forthaven_core/`
8. `dart pub global activate coverage` then `format_coverage` to `coverage/lcov.info`
9. Coverage gate script: parse `lcov.info`, compute coverage on `lib/src/crypto/` and `lib/src/vault/`, fail if either < 90%.
10. Upload `coverage/lcov.info` as artifact.

A second job `slow-tests` (trigger: `workflow_dispatch` only) runs `dart test --tags slow`.

## 10. ADR 0001 — omit `HEADER_HMAC`

Path: `DECISIONS/0001-omit-header-hmac.md`. Status: `accepted`. Template per design doc §11.5 (Context / Options considered / Decision / Consequences). Documents that the AAD binding of XChaCha20-Poly1305 over the full header makes a separate HMAC-SHA256 field redundant; future formats reintroducing it bump `FORMAT_VER`.

## 11. Commit sequence (on `develop`, no push)

1. `chore(workspace): bootstrap pub workspace and analysis options`
2. `docs(adr): add ADR 0001 omit header HMAC`
3. `feat(crypto): add SecureBytes with zero-out on dispose`
4. `test(crypto): add SecureBytes zero-out test`
5. `feat(crypto): add Argon2id wrapper with calibratable params`
6. `test(crypto): add Argon2id RFC 9106 vector and slow-tagged production test`
7. `feat(crypto): add XChaCha20-Poly1305 AEAD wrapper`
8. `test(crypto): add XChaCha20-Poly1305 vector and tamper tests`
9. `feat(crypto): add HKDF-SHA256 wrapper`
10. `test(crypto): add HKDF-SHA256 RFC 5869 vectors`
11. `feat(model): add Vault, Entry, Relation, Tombstone, Tag, Settings`
12. `feat(vault): add deterministic JSON codec`
13. `feat(vault): add VaultWriter producing .haven bytes`
14. `feat(vault): add VaultReader parsing .haven bytes`
15. `test(vault): add roundtrip, tamper, downgrade, wrong-passphrase tests + golden file`
16. `chore(scripts): add Argon2 calibration benchmark`
17. `chore(ci): add GitHub Actions workflow with analyze, test, coverage, no-print lint`
18. `docs(core): add forthaven_core README with usage paragraph`

Each commit is self-contained: `dart analyze --fatal-infos` and `dart test` pass at that commit.

## 12. Definition of Done (per kickoff §7)

- `dart analyze --fatal-infos` → 0 errors, 0 warnings, 0 infos.
- `dart test --coverage` → coverage ≥ 90% on `lib/src/crypto/` and `lib/src/vault/`.
- Round-trip test: `Vault → bytes → Vault` yields a model-equal Vault. Byte-stability of the format is enforced by the golden-file test (deterministic salt/nonce in test mode).
- Tamper test passes for every header region.
- Wrong-passphrase test throws `WrongPassphraseException` with no leak.
- Bench script reports Argon2 production-params median (target ≤ 1.5 s on the dev machine; documented if exceeded).
- `scripts/bench_argon2.dart` exists and is documented in `forthaven_core/README.md`.
- `forthaven_core/README.md` describes usage in one paragraph.
- No `TODO` strings in code.
- ADR 0001 is in `accepted` state.

## 13. Risks and mitigations specific to M1

| Risk | Mitigation |
|---|---|
| Pure-Dart Argon2id too slow even at fast params on CI | Use `fast()` params (m=8 MiB, t=1, p=1); slow vector tagged separately |
| `package:cryptography` API drift between versions | Pin minor version in pubspec; isolate behind our wrappers |
| Deterministic JSON broken by Dart version differences | Custom encoder controls all ordering; golden file catches drift |
| Coverage tooling friction on Windows dev machine | CI runs on Linux; local dev measures coverage best-effort |
| `cryptography_flutter` proves needed earlier | Document at M3 boundary; M1 API is unchanged |

## 14. Open questions

None. All ambiguities resolved in brainstorming session 2026-04-24.
