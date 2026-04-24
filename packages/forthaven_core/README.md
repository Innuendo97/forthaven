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
  final passphrase = SecureBytes.fromList(
    'correct horse battery staple'.codeUnits,
  );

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
dart test                              # default suite (Argon2 fast params)
dart test --tags slow --run-skipped    # vector validation at production parameters
```

Coverage gate is enforced in CI at >=90% on `lib/src/crypto/` and
`lib/src/vault/`.

## Benchmark

```bash
dart run scripts/bench_argon2.dart
```

Reports min/median/max per Argon2id preset on the current device. Used
to calibrate per-device parameters per the design doc §4.3 (target
median <= 1.5 s on the production preset). Pure-Dart timings are
pessimistic; the Flutter app enables `cryptography_flutter` (FFI) for a
~50-100x speedup behind the same API.

## File format

`.haven` v1 layout, key derivation, and AAD binding rules are
documented in
[`docs/superpowers/specs/2026-04-24-m1-crypto-foundation-design.md`](../../docs/superpowers/specs/2026-04-24-m1-crypto-foundation-design.md).
The decision to omit a separate `HEADER_HMAC` (v1) is recorded in
[`DECISIONS/0001-omit-header-hmac.md`](../../DECISIONS/0001-omit-header-hmac.md).
