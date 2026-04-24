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
