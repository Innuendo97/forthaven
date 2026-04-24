# Golden vault fixtures

`vault_v1_canonical.haven` is a frozen `.haven` v1 binary produced by
`regenerate.dart` with a deterministic `Random(42)`. It is read by
`vault_roundtrip_test.dart` (the "golden round-trip" test) to detect
accidental changes to the file format.

If a change to the file format is intentional, regenerate the file:

    dart run packages/forthaven_core/test/vault/golden/regenerate.dart

and commit both the binary and the test update.
