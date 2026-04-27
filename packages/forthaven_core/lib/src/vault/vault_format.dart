/// Layout constants for the `.haven` file format.
///
/// Two versions are supported:
///
/// * **v1** (header 92 bytes, no compression byte) — see
///   `docs/superpowers/specs/2026-04-24-m1-crypto-foundation-design.md` §5.
/// * **v2** (header 93 bytes, `COMPRESSION_ID` byte at offset 60) — see
///   `DECISIONS/0002-deflate-instead-of-zstd-in-v2.md`.
///
/// Writers default to v2 with deflate. Readers accept both v1 and v2.
abstract final class VaultFormat {
  // "FORTHVEN"
  static const List<int> magic = [
    0x46, 0x4F, 0x52, 0x54, 0x48, 0x56, 0x45, 0x4E, //
  ];
  static const int formatVersionV1 = 1;
  static const int formatVersionV2 = 2;
  static const int currentFormatVersion = formatVersionV2;

  static const int kdfIdArgon2id = 0x01;
  static const int aeadIdXChaCha20Poly1305 = 0x01;

  // COMPRESSION_ID values. Reserved values are rejected by readers.
  static const int compressionIdNone = 0x00;
  static const int compressionIdDeflate = 0x01;
  // 0x02 is RESERVED for future zstd support.

  // Common header fields (offsets identical in v1 and v2).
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

  // v1 layout: NONCE at 60, CIPHERTEXT_LEN at 84, header total 92.
  static const int nonceOffsetV1 = 60;
  static const int ciphertextLenOffsetV1 = 84;
  static const int headerLengthV1 = 92;

  // v2 layout: COMPRESSION_ID at 60, NONCE at 61, CIPHERTEXT_LEN at 85,
  // header total 93.
  static const int compressionIdOffsetV2 = 60;
  static const int nonceOffsetV2 = 61;
  static const int ciphertextLenOffsetV2 = 85;
  static const int headerLengthV2 = 93;

  static const int nonceLength = 24;
  static const int ciphertextLenLength = 8;
  static const int tagLength = 16;

  static const String hkdfInfoData = 'forthaven-data-v1';
}
