/// forthaven_core — pure Dart core: crypto, vault format, model.
///
/// Public API is exported from this barrel. Internal implementation
/// lives under `lib/src/` and must not be imported directly.
library;

export 'src/crypto/argon2id.dart';
export 'src/crypto/hkdf.dart';
export 'src/crypto/secure_bytes.dart';
export 'src/crypto/xchacha20_poly1305.dart';
export 'src/merge/merge_conflict.dart';
export 'src/merge/merge_result.dart';
export 'src/merge/vault_merger.dart';
export 'src/model/entry.dart';
export 'src/model/entry_kind.dart';
export 'src/model/relation.dart';
export 'src/model/settings.dart';
export 'src/model/tag.dart';
export 'src/model/tombstone.dart';
export 'src/model/vault.dart';
export 'src/vault/compression.dart';
export 'src/vault/exceptions.dart';
export 'src/vault/vault_codec.dart';
export 'src/vault/vault_format.dart';
export 'src/vault/vault_reader.dart';
export 'src/vault/vault_writer.dart';
