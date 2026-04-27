# forthaven

Forthaven, un vault personale cifrato cross-platform local-first.

## Stato

Milestone M2 (persistenza, compressione, merge) — completata.
Vedi `docs/superpowers/specs/` per le specifiche e
`docs/superpowers/plans/` per i piani di implementazione.

## Workspace

- `packages/forthaven_core/` — core pure-Dart (crypto, vault format, model, merge).
  Vedi [packages/forthaven_core/README.md](packages/forthaven_core/README.md).
- `packages/forthaven_persistence/` — file I/O atomico per `.haven` (richiede `dart:io`).
  Vedi [packages/forthaven_persistence/README.md](packages/forthaven_persistence/README.md).
- `scripts/bench_argon2.dart` — benchmark di calibrazione Argon2id.
- `DECISIONS/` — Architecture Decision Records.

## Comandi principali

```bash
dart pub get                                  # risolve il workspace
dart analyze --fatal-infos                    # analisi statica
dart test                                     # test (default suite)
dart test --tags slow --run-skipped           # test con parametri Argon2 di produzione
dart run scripts/bench_argon2.dart            # benchmark Argon2
```
