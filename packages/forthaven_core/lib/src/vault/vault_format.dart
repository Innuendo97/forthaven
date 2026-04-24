/// Layout constants for the `.haven` v1 file format.
///
/// See `docs/superpowers/specs/2026-04-24-m1-crypto-foundation-design.md`
/// §5 for the byte-by-byte definition.
abstract final class VaultFormat {
  // "FORTHVEN"
  static const List<int> magic = [
    0x46, 0x4F, 0x52, 0x54, 0x48, 0x56, 0x45, 0x4E, //
  ];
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
