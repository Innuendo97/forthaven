# forthaven_persistence

Atomic file I/O wrapper for the `.haven` format. Sits on top of
[forthaven_core](../forthaven_core/README.md) and adds the two pieces
the core deliberately omits: `dart:io` access, and crash-safe writes.

## What's in here

- `AtomicWriter.write(file, bytes)` — write to a temp file in the same
  directory, flush, then rename over the destination. Cross-platform
  via `File.rename`. POSIX gives you a true atomic rename within the
  same filesystem; Windows is best-effort on a single volume (do not
  span volumes between `file` and the temp file).
- `VaultFile(path)` — high-level handle that wraps `AtomicWriter` and
  keeps a single rolling backup at `<path>.bak`. Each successful
  `write` first copies the current on-disk file to `.bak` (overwriting
  any earlier backup), then atomically replaces the main file.

## Quick start

```dart
import 'package:forthaven_core/forthaven_core.dart';
import 'package:forthaven_persistence/forthaven_persistence.dart';

Future<void> main() async {
  final vault = Vault.emptyAt(DateTime.now().toUtc(), vaultId: 'mine');
  final passphrase = SecureBytes.fromList('correct horse battery staple'.codeUnits);

  final bytes = await VaultWriter().encode(
    vault: vault,
    passphrase: passphrase,
    params: Argon2idParams.production(),
  );
  passphrase.dispose();

  await VaultFile('mine.haven').write(bytes);
}
```

## Limitations

- `File.rename` is **not** guaranteed atomic across filesystems on
  Windows. Keep the destination and temp file on the same volume —
  which the writer enforces by placing the temp file alongside the
  destination.
- Backup is single-rolling: only one `.haven.bak` is kept. Numbered
  generations are out of scope for M2.
- This package depends on `dart:io`. Do not import it from web or
  pure-Dart contexts; use `forthaven_core` directly there.
