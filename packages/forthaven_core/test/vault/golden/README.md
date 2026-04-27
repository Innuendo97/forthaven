# Golden vault fixtures

Two binaries live here:

- `vault_v1_canonical.haven` — frozen `.haven` **v1** fixture from M1
  (header 92 bytes, no compression byte). Kept as a backward-compat
  fixture: the current `VaultReader` must continue to decode it.
  **Do not regenerate**: the current writer emits v2 only; v1 is
  historical.

- `vault_v2_canonical.haven` — `.haven` **v2** fixture (header 93
  bytes, `COMPRESSION_ID = deflate`). Produced by `regenerate.dart`
  with deterministic `Random(42)` and read by `vault_roundtrip_test`
  to detect accidental changes to the v2 format.

If a change to the v2 file format is intentional, regenerate the v2
file:

    dart run packages/forthaven_core/test/vault/golden/regenerate.dart

and commit both the binary and the test update.
