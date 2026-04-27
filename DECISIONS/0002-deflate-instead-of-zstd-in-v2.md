# 0002. Use Deflate (zlib) instead of zstd for `.haven` v2 compression

Date: 2026-04-27
Status: accepted

## Context

`FORTHAVEN_DESIGN.md` §4.4 specifies that the JSON payload of a `.haven`
file should be compressed with **zstd at level 3** before being encrypted.
The M2 plan (`docs/superpowers/plans/2026-04-24-m2-persistence-compression-merge.md`)
assumed `package:archive` exposed a `ZStandardEncoder` / `ZStandardDecoder`
suitable for use from `forthaven_core`.

That assumption is wrong. As of 2026-04-27:

- `package:archive` 3.x and 4.x ship gzip, zlib (deflate), bzip2, xz,
  tar and zip codecs. **No zstd codec, ever** (changelog confirms).
- pub.dev pure-Dart options for zstd:
  - `just_zstd` 0.2.0 — *decode only*, no encoder.
  - `libcompress` 1.0.0 — claims zstd but is a fresh, unreviewed,
    low-trust v1.0.0 release; not acceptable for a security-critical
    file format.
- Every other zstd package on pub.dev (`zstandard`, `es_compression`,
  `zstd`, `zstd_ffi`, `zstd_native`, `catalyst_compression`) is FFI- or
  native-plugin-based.

`forthaven_core` is constrained by `CLAUDE.md` to be pure Dart with no
`dart:io`, `dart:html`, `dart:ffi`, or platform plugins. Adding an FFI
binding to satisfy zstd would break that contract and the M1 design
doc §2 reuse story (CLI / server / web).

## Options considered

1. **Use Deflate (zlib) via `package:archive` (chosen).**
   - Pro: pure-Dart fallback ships in `package:archive`; on the Dart VM
     it transparently delegates to the native `ZLibCodec` for
     performance. No FFI, no native plugins, no new top-level deps
     beyond `archive` (already justified for future codec needs).
   - Pro: deflate is RFC 1951, well-understood, ubiquitous, predictable
     output, mature library code.
   - Con: ratio is ~10–20% worse than zstd-3 on JSON. For a vault that
     is normally well under 1 MiB, this is irrelevant.
   - Con: deflate decompression is slower than zstd; again, irrelevant
     for our payload sizes.

2. **Defer compression entirely. Emit v2 with `COMPRESSION_ID = NONE`
   on every write until a real codec is available.**
   - Pro: no lock-in.
   - Con: ships a v2 format that does nothing v1 didn't already do; the
     M2 deliverable explicitly calls for compression to be present in
     v2 (design doc §8 M2 line 1).

3. **Add an FFI binding to zstd in `forthaven_core`.**
   - Pro: matches the design doc literally.
   - Con: violates the hard rule in `CLAUDE.md` ("forthaven_core must
     not import flutter, dart:io, or dart:html"). The spirit of that
     rule extends to `dart:ffi` and to native plugins — both prevent
     reuse in environments without platform-specific binaries.

4. **Move compression out of `forthaven_core` into
   `forthaven_persistence` (which already pulls in `dart:io`).**
   - Pro: lets `forthaven_persistence` use an FFI zstd binding without
     polluting the core.
   - Con: the file format `.haven` is owned by the core; making the
     reader/writer agnostic to compression and pushing compression to
     a higher layer would require revising §4.1 and §4.4 of the design
     doc and would scatter the format definition across two packages.
     Worse, every consumer of `forthaven_core` would have to bring its
     own compressor to read or write the format, breaking the "core is
     a self-contained codec for `.haven`" promise.

## Decision

Adopt **Option 1**. `.haven` v2 uses **Deflate (zlib, RFC 1951 +
adler32 wrapper from RFC 1950) at level 6** as the only supported
compression algorithm in v2.

Compression IDs in the v2 header are reserved as follows:

| `COMPRESSION_ID` | Meaning |
|---|---|
| `0x00` | None — payload stored as plaintext JSON. |
| `0x01` | Deflate (zlib, RFC 1950). |
| `0x02` | **Reserved** for zstd; not yet emitted by any writer. A future format revision (most likely v3, but possibly v2 once a trustworthy pure-Dart or FFI-isolated zstd codec is in scope) may activate this. |

Other values are invalid; readers must reject them.

Implementation lives in `packages/forthaven_core/lib/src/vault/compression.dart`
and uses `package:archive` (`ZLibEncoder` / `ZLibDecoder`).

## Consequences

- The design document §4.4 reference to "zstd livello 3" is **out of
  date as of v2** and shall be updated in a follow-up edit (M8 doc
  pass) to "Deflate v2; zstd reserved for future". This ADR is the
  authoritative source for v2 behaviour.
- Vault files are slightly larger than the design doc anticipated.
  Acceptable: typical vault size is dominated by ciphertext entropy,
  not compression ratio.
- Tests for the reader must cover both `COMPRESSION_ID = 0x00` and
  `COMPRESSION_ID = 0x01`, and must reject `0x02` and other unknown
  values until a codec is wired up.
- Switching to zstd later is an **additive** change: bump
  `COMPRESSION_ID` to `0x02` in the writer, add a zstd codec to the
  reader, keep deflate support indefinitely for backward compatibility.
