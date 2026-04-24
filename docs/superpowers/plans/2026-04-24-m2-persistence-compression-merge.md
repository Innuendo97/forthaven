# M2 Persistence, Compression, Merge — Implementation Plan

> **Per chi apre una nuova sessione di Claude Code:** invoca `superpowers:using-superpowers`, poi `superpowers:executing-plans`. Esegui i task nell'ordine, marca le checkbox, una commit per task. Il plan è autosufficiente — leggilo per intero prima di iniziare.

**Goal:** introdurre persistenza su disco (atomic write con backup), compressione zstd opzionale del payload (bumpa `FORMAT_VER` a 2 mantenendo compat retroattiva con v1), e logica di merge deterministica LWW + tombstone su due vault distinti. M2 non tocca UI.

**Prerequisiti (da verificare prima di iniziare):**
- `git status` su `develop` deve essere pulito.
- `git log --oneline | head -15` deve mostrare i 15 commit di M1 culminanti in `docs(plan): add M1 crypto foundation implementation plan` o successivi.
- `dart pub get && dart analyze --fatal-infos && cd packages/forthaven_core && dart test && cd ../..` deve essere tutto verde.
- M1 DoD verificata: coverage ≥90% su `lib/src/crypto/` e `lib/src/vault/`, ADR 0001 in stato `accepted`, benchmark eseguito.

**Documenti da rileggere a inizio sessione:**
1. `CLAUDE.md` (project root) — convenzioni linguistiche, vincoli non negoziabili.
2. `utils/FORTHAVEN_DESIGN.md` §3.4 (tombstone/versioning), §4.4 (cifratura payload), §8 M2, §11 (linee guida agent).
3. `forthaven/docs/superpowers/specs/2026-04-24-m1-crypto-foundation-design.md` — sezione 5 (formato file v1) per estendere a v2.
4. `forthaven/DECISIONS/0001-omit-header-hmac.md` — formato senza HEADER_HMAC.
5. Memorie utente in `~/.claude/projects/.../memory/MEMORY.md` (regole di lingua + commit brevi senza Co-Authored-By).

**Architettura:** un nuovo package `packages/forthaven_persistence/` (dipende da `dart:io`) per file I/O atomico. Estensioni in `forthaven_core` per: compressione zstd opzionale dietro `FORMAT_VER=2`, modulo `merge/` con regole LWW + tombstone. Nessuna modifica retroattiva al formato v1: writer di default produce v2 con compressione, reader supporta sia v1 sia v2.

**Tech Stack aggiuntivo:** `package:archive ^3.6.0` per zstd (pure-Dart, no FFI), `package:path ^1.9.0` per path manipulation cross-platform.

**Branch policy:** continui su `develop`, commit atomici, conventional commits in inglese, **subject-only senza body** e **mai `Co-Authored-By: Claude` o firme dell'agente**, mai `git push` senza richiesta esplicita.

---

## Open questions — brainstormare a inizio sessione

Prima di scrivere codice, validare con l'utente queste decisioni che ho preso scrivendo il plan:

1. **zstd via `package:archive`**: `archive` è puro Dart e supporta zstd decode + encode. Alternativa: `package:zstandard` (FFI, più veloce ma con binding nativo). Scelta proposta: **archive** perché mantiene `forthaven_core` Dart-only e zstd level 3 compresso ~30 KB/s in pure Dart è accettabile per vault tipici (<10 MB).
2. **`FORMAT_VER=2` con flag di compressione vs `FORMAT_VER` separati per ogni combinazione**: scelto **bump a v2 con `COMPRESSION_ID` byte aggiunto**. Reader v2 sa decodificare anche file che dichiarano "no compression". Writer v2 emette sempre con compressione abilitata. Reader supporta v1 (no compression byte, niente compressione) e v2.
3. **Atomic rename su Windows**: `File.rename()` su Dart usa `MoveFileEx` con flag corretti. Cross-platform funziona ma su Windows non è atomico se source e dest sono su volumi diversi. Limitation documentata in README.
4. **Backup `.haven.bak`**: scelto **single rolling backup** (un solo `.bak`, sovrascritto a ogni write). Alternative: numerati `.bak.1`, `.bak.2`. Più conservativo ma fuori scope per M2.
5. **Merge UI conflict resolution**: M2 produce una `MergeResult` con campo `conflicts: List<MergeConflict>`. La risoluzione interattiva è **scope di M7** (QR Bridge). M2 espone solo l'API e una strategia "auto-resolve LWW".

Se l'utente conferma 1–5, procedi. Se dissente, aggiorna il plan prima.

---

## File Structure

**Nuovo package `packages/forthaven_persistence/`:**
- `pubspec.yaml`, `analysis_options.yaml`, `README.md`
- `lib/forthaven_persistence.dart` — barrel
- `lib/src/vault_file.dart` — classe `VaultFile` con read/write atomico + backup
- `lib/src/atomic_writer.dart` — helper tempfile + fsync + rename
- `test/vault_file_test.dart`
- `test/atomic_writer_test.dart`

**Estensioni in `packages/forthaven_core/`:**
- `lib/src/vault/vault_format.dart` — aggiunti costanti per v2 (`FORMAT_VER=2`, `COMPRESSION_ID_NONE=0`, `COMPRESSION_ID_ZSTD=1`, header v2 lungo 93 byte)
- `lib/src/vault/vault_writer.dart` — opzione `useCompression: true` di default, emette v2
- `lib/src/vault/vault_reader.dart` — accetta sia v1 sia v2, decompressione condizionale
- `lib/src/merge/` (nuovo): `merge_result.dart`, `merge_conflict.dart`, `vault_merger.dart`
- Test: `test/vault/vault_v2_test.dart`, `test/vault/vault_v1_compat_test.dart`, `test/merge/vault_merger_test.dart`

**Aggiornamenti workspace:**
- `pubspec.yaml` root: aggiungere `packages/forthaven_persistence` al `workspace:`

---

## Task 1: Aggiungere `package:archive` e nuovo package persistence al workspace

**Files:**
- Modify: `pubspec.yaml` (root)
- Create: `packages/forthaven_persistence/pubspec.yaml`
- Create: `packages/forthaven_persistence/analysis_options.yaml`
- Create: `packages/forthaven_persistence/lib/forthaven_persistence.dart`
- Modify: `packages/forthaven_core/pubspec.yaml` (aggiungere `archive`)

- [ ] **Step 1: Aggiungere il package al workspace root**

In `pubspec.yaml` root, sostituire la sezione `workspace:` con:

```yaml
workspace:
  - packages/forthaven_core
  - packages/forthaven_persistence
```

- [ ] **Step 2: Aggiungere `archive` come dipendenza di forthaven_core**

In `packages/forthaven_core/pubspec.yaml`, aggiungere sotto `dependencies:`:

```yaml
  archive: ^3.6.0
```

- [ ] **Step 3: Creare il pubspec del nuovo package**

`packages/forthaven_persistence/pubspec.yaml`:

```yaml
name: forthaven_persistence
description: >-
  File I/O atomico per il formato .haven. Wrappa forthaven_core e
  aggiunge tempfile + fsync + rename + backup .haven.bak.
publish_to: 'none'
version: 0.1.0

environment:
  sdk: ^3.5.0

resolution: workspace

dependencies:
  forthaven_core: any
  path: ^1.9.0

dev_dependencies:
  test: ^1.25.0
  very_good_analysis: ^6.0.0
```

- [ ] **Step 4: analysis_options + barrel vuoto**

`packages/forthaven_persistence/analysis_options.yaml`:

```yaml
include: ../../analysis_options.yaml
```

`packages/forthaven_persistence/lib/forthaven_persistence.dart`:

```dart
/// forthaven_persistence — file I/O atomico per .haven.
library;
```

- [ ] **Step 5: Risolvere e verificare**

Run: `dart pub get && dart analyze --fatal-infos`
Expected: `No issues found!`

- [ ] **Step 6: Commit**

```bash
git add pubspec.yaml packages/forthaven_core/pubspec.yaml packages/forthaven_persistence/
git commit -m "chore(workspace): add forthaven_persistence package and archive dep"
```

---

## Task 2: Estendere `VaultFormat` per v2 (compression byte)

**Files:**
- Modify: `packages/forthaven_core/lib/src/vault/vault_format.dart`

- [ ] **Step 1: Aggiungere costanti v2**

Sostituire `vault_format.dart` con:

```dart
/// Layout constants for the `.haven` file format.
///
/// Two versions supported:
///   v1 — header 92 bytes, no compression byte (FORMAT_VER=1).
///   v2 — header 93 bytes, COMPRESSION_ID byte after AEAD_ID (FORMAT_VER=2).
abstract final class VaultFormat {
  static const List<int> magic = [0x46, 0x4F, 0x52, 0x54, 0x48, 0x56, 0x45, 0x4E];
  static const int formatVersionV1 = 1;
  static const int formatVersionV2 = 2;
  static const int currentFormatVersion = formatVersionV2;

  static const int kdfIdArgon2id = 0x01;
  static const int aeadIdXChaCha20Poly1305 = 0x01;
  static const int compressionIdNone = 0x00;
  static const int compressionIdZstd = 0x01;

  // Common fields (offsets identical in v1 and v2 for these).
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

  // v1: NONCE at 60.
  static const int nonceOffsetV1 = 60;
  static const int ciphertextLenOffsetV1 = 84;
  static const int headerLengthV1 = 92;

  // v2: COMPRESSION_ID at 60, NONCE at 61.
  static const int compressionIdOffsetV2 = 60;
  static const int nonceOffsetV2 = 61;
  static const int ciphertextLenOffsetV2 = 85;
  static const int headerLengthV2 = 93;

  static const int nonceLength = 24;
  static const int ciphertextLenLength = 8;
  static const int tagLength = 16;

  static const String hkdfInfoData = 'forthaven-data-v1';
}
```

- [ ] **Step 2: Verifica analyzer**

Run: `dart analyze --fatal-infos`
Expected: `No issues found!` (i Writer/Reader esistenti useranno ancora le costanti vecchie tramite alias).

> Nota: i `nonceOffset`, `ciphertextLenOffset`, `headerLength` originali sono stati rimossi perché ora dipendono dalla versione. Writer e Reader saranno aggiornati nei task successivi.

Run: `dart analyze --fatal-infos` produrrà errori in `vault_writer.dart` e `vault_reader.dart` perché usano i nomi vecchi. Va bene — saranno fixati nel Task 4.

- [ ] **Step 3: Commit (parziale, intenzionale)**

> Eccezione alla regola "ogni commit deve essere verde": questo è un commit di refactor di costanti il cui consumer cambierà nel Task 4. Per mantenere la regola, accorpa Task 2+3+4 in un unico commit eseguendoli in sequenza senza commit intermedi.

Salta direttamente al Task 3.

---

## Task 3: Implementare compressione zstd

**Files:**
- Create: `packages/forthaven_core/lib/src/vault/compression.dart`
- Modify: `packages/forthaven_core/lib/forthaven_core.dart`
- Create: `packages/forthaven_core/test/vault/compression_test.dart`

- [ ] **Step 1: Test fallente**

`packages/forthaven_core/test/vault/compression_test.dart`:

```dart
import 'dart:convert';
import 'dart:typed_data';

import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

void main() {
  group('Compression', () {
    test('compress + decompress round-trip', () {
      final pt = Uint8List.fromList(utf8.encode('hello world ' * 100));
      final ct = Compression.zstdEncode(pt);
      expect(ct.length, lessThan(pt.length));
      final back = Compression.zstdDecode(ct);
      expect(back, equals(pt));
    });

    test('empty input round-trip', () {
      final ct = Compression.zstdEncode(Uint8List(0));
      final back = Compression.zstdDecode(ct);
      expect(back, isEmpty);
    });

    test('decode garbage throws FormatException', () {
      expect(
        () => Compression.zstdDecode(Uint8List.fromList([0xFF, 0xFF, 0xFF])),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
```

- [ ] **Step 2: Implementare wrapper**

`packages/forthaven_core/lib/src/vault/compression.dart`:

```dart
import 'dart:typed_data';

import 'package:archive/archive.dart' as a;

abstract final class Compression {
  static Uint8List zstdEncode(Uint8List input, {int level = 3}) {
    final encoder = a.ZStandardEncoder();
    final out = encoder.encode(input, level: level);
    return Uint8List.fromList(out);
  }

  static Uint8List zstdDecode(Uint8List input) {
    if (input.isEmpty) return Uint8List(0);
    try {
      final decoder = a.ZStandardDecoder();
      final out = decoder.decodeBytes(input);
      return Uint8List.fromList(out);
    } catch (e) {
      throw FormatException('zstd decode failed: $e');
    }
  }
}
```

- [ ] **Step 3: Export e test**

Append a `forthaven_core.dart`: `export 'src/vault/compression.dart';`

Run: `dart test packages/forthaven_core/test/vault/compression_test.dart`
Expected: 3 test passano.

> Se `archive` non espone `ZStandardEncoder` con la signature attesa, controlla la versione installata e adatta. Le API più recenti usano `ZStandardEncoder().encode(data)` senza `level` named param oppure `level` posizionale.

---

## Task 4: Aggiornare `VaultWriter` per emettere v2 con compressione

**Files:**
- Modify: `packages/forthaven_core/lib/src/vault/vault_writer.dart`
- Modify: `packages/forthaven_core/test/vault/vault_writer_test.dart` (aggiornare assertions per v2)
- Create: `packages/forthaven_core/test/vault/vault_v2_test.dart`

- [ ] **Step 1: Riscrivere `VaultWriter` per v2**

Sostituire il contenuto di `vault_writer.dart`:

```dart
import 'dart:math';
import 'dart:typed_data';

import '../crypto/argon2id.dart';
import '../crypto/hkdf.dart';
import '../crypto/secure_bytes.dart';
import '../crypto/xchacha20_poly1305.dart';
import '../model/vault.dart';
import 'compression.dart';
import 'vault_codec.dart';
import 'vault_format.dart';

final class VaultWriter {
  VaultWriter({Random? random, this.useCompression = true})
      : _random = random ?? Random.secure();

  final Random _random;
  final bool useCompression;
  final Argon2id _argon = Argon2id();
  final XChaCha20Poly1305 _aead = XChaCha20Poly1305();

  Future<Uint8List> encode({
    required Vault vault,
    required SecureBytes passphrase,
    required Argon2idParams params,
  }) async {
    final salt = _randomBytes(VaultFormat.saltLength);
    final nonce = _randomBytes(VaultFormat.nonceLength);

    final masterKey = await _argon.deriveKey(
      password: passphrase, salt: salt, params: params,
    );
    try {
      final dataKeyBytes = await Hkdf.deriveSha256(
        ikm: masterKey,
        salt: salt,
        info: Uint8List.fromList(VaultFormat.hkdfInfoData.codeUnits),
      );
      final dataKey = SecureBytes.fromList(dataKeyBytes);
      try {
        final json = VaultCodec.encodeDeterministic(vault.toJson());
        final compressionId = useCompression
            ? VaultFormat.compressionIdZstd
            : VaultFormat.compressionIdNone;
        final plaintext = useCompression
            ? Compression.zstdEncode(json)
            : json;

        final header = _buildHeaderV2(
          params: params,
          salt: salt,
          compressionId: compressionId,
          nonce: nonce,
          ciphertextLen: plaintext.length,
        );

        final ctWithTag = await _aead.encrypt(
          key: dataKey, nonce: nonce, plaintext: plaintext, aad: header,
        );

        final out = Uint8List(header.length + ctWithTag.length)
          ..setRange(0, header.length, header)
          ..setRange(header.length, header.length + ctWithTag.length, ctWithTag);
        return out;
      } finally {
        dataKey.dispose();
      }
    } finally {
      masterKey.dispose();
    }
  }

  Uint8List _randomBytes(int length) {
    final out = Uint8List(length);
    for (var i = 0; i < length; i++) {
      out[i] = _random.nextInt(256);
    }
    return out;
  }

  Uint8List _buildHeaderV2({
    required Argon2idParams params,
    required Uint8List salt,
    required int compressionId,
    required Uint8List nonce,
    required int ciphertextLen,
  }) {
    final header = Uint8List(VaultFormat.headerLengthV2);
    header.setRange(VaultFormat.magicOffset,
        VaultFormat.magicOffset + VaultFormat.magicLength, VaultFormat.magic);
    final view = ByteData.sublistView(header);
    view.setUint16(VaultFormat.formatVerOffset, VaultFormat.formatVersionV2);
    header[VaultFormat.kdfIdOffset] = VaultFormat.kdfIdArgon2id;
    header.setRange(
      VaultFormat.kdfParamsOffset,
      VaultFormat.kdfParamsOffset + VaultFormat.kdfParamsLength,
      params.encode(),
    );
    header.setRange(VaultFormat.saltOffset,
        VaultFormat.saltOffset + VaultFormat.saltLength, salt);
    header[VaultFormat.aeadIdOffset] = VaultFormat.aeadIdXChaCha20Poly1305;
    header[VaultFormat.compressionIdOffsetV2] = compressionId;
    header.setRange(
      VaultFormat.nonceOffsetV2,
      VaultFormat.nonceOffsetV2 + VaultFormat.nonceLength,
      nonce,
    );
    view.setUint64(VaultFormat.ciphertextLenOffsetV2, ciphertextLen);
    return header;
  }
}
```

- [ ] **Step 2: Aggiornare `vault_writer_test.dart`**

Sostituire le assertions sui field offset con le rispettive v2:
- `VaultFormat.headerLengthV1` → `VaultFormat.headerLengthV2`
- `VaultFormat.ciphertextLenOffset` → `VaultFormat.ciphertextLenOffsetV2`
- aggiungere assertion: `out[VaultFormat.compressionIdOffsetV2] == VaultFormat.compressionIdZstd`
- aggiungere assertion: `view.getUint16(VaultFormat.formatVerOffset) == 2`

- [ ] **Step 3: Test v2 dedicato**

`packages/forthaven_core/test/vault/vault_v2_test.dart`:

```dart
import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

void main() {
  group('Format v2 (zstd)', () {
    test('writer emits v2 with compression on by default', () async {
      final v = Vault.emptyAt(DateTime.utc(2026), vaultId: 'x');
      final pwd = SecureBytes.fromList('pp'.codeUnits);
      final out = await VaultWriter().encode(
        vault: v, passphrase: pwd, params: Argon2idParams.fast(),
      );
      expect(out[VaultFormat.compressionIdOffsetV2],
          equals(VaultFormat.compressionIdZstd));
      pwd.dispose();
    });

    test('useCompression: false emits v2 with COMPRESSION_ID=NONE', () async {
      final v = Vault.emptyAt(DateTime.utc(2026), vaultId: 'x');
      final pwd = SecureBytes.fromList('pp'.codeUnits);
      final out = await VaultWriter(useCompression: false).encode(
        vault: v, passphrase: pwd, params: Argon2idParams.fast(),
      );
      expect(out[VaultFormat.compressionIdOffsetV2],
          equals(VaultFormat.compressionIdNone));
      pwd.dispose();
    });
  });
}
```

---

## Task 5: Aggiornare `VaultReader` per supportare v1 e v2

**Files:**
- Modify: `packages/forthaven_core/lib/src/vault/vault_reader.dart`
- Create: `packages/forthaven_core/test/vault/vault_v1_compat_test.dart`

- [ ] **Step 1: Riscrivere `VaultReader` con dispatch v1/v2**

Sostituire `vault_reader.dart`. Aggiungi un metodo `_decodeV1` e `_decodeV2` selezionati in base a `FORMAT_VER`. Lo schema è identico a quello attuale per v1 (offset originali) e per v2 usa i nuovi offset + decompressione condizionale.

```dart
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart' as c;

import '../crypto/argon2id.dart';
import '../crypto/hkdf.dart';
import '../crypto/secure_bytes.dart';
import '../crypto/xchacha20_poly1305.dart';
import '../model/vault.dart';
import 'compression.dart';
import 'exceptions.dart';
import 'vault_codec.dart';
import 'vault_format.dart';

final class VaultReader {
  VaultReader();

  final Argon2id _argon = Argon2id();
  final XChaCha20Poly1305 _aead = XChaCha20Poly1305();

  Future<Vault> decode({
    required Uint8List bytes,
    required SecureBytes passphrase,
  }) async {
    if (bytes.length < VaultFormat.headerLengthV1 + VaultFormat.tagLength) {
      throw InvalidVaultFormatException('buffer too short');
    }
    for (var i = 0; i < VaultFormat.magicLength; i++) {
      if (bytes[i] != VaultFormat.magic[i]) {
        throw InvalidVaultFormatException('MAGIC mismatch');
      }
    }
    final ver = ByteData.sublistView(bytes).getUint16(VaultFormat.formatVerOffset);
    switch (ver) {
      case VaultFormat.formatVersionV1:
        return _decodeV1(bytes, passphrase);
      case VaultFormat.formatVersionV2:
        return _decodeV2(bytes, passphrase);
      default:
        throw UnsupportedFormatVersionException(ver);
    }
  }

  Future<Vault> _decodeV1(Uint8List bytes, SecureBytes passphrase) async {
    return _decryptAndParse(
      bytes: bytes,
      passphrase: passphrase,
      headerLength: VaultFormat.headerLengthV1,
      nonceOffset: VaultFormat.nonceOffsetV1,
      ciphertextLenOffset: VaultFormat.ciphertextLenOffsetV1,
      compressionId: VaultFormat.compressionIdNone,
    );
  }

  Future<Vault> _decodeV2(Uint8List bytes, SecureBytes passphrase) async {
    if (bytes.length < VaultFormat.headerLengthV2 + VaultFormat.tagLength) {
      throw InvalidVaultFormatException('v2 buffer too short');
    }
    final compressionId = bytes[VaultFormat.compressionIdOffsetV2];
    if (compressionId != VaultFormat.compressionIdNone &&
        compressionId != VaultFormat.compressionIdZstd) {
      throw InvalidVaultFormatException('unknown COMPRESSION_ID');
    }
    return _decryptAndParse(
      bytes: bytes,
      passphrase: passphrase,
      headerLength: VaultFormat.headerLengthV2,
      nonceOffset: VaultFormat.nonceOffsetV2,
      ciphertextLenOffset: VaultFormat.ciphertextLenOffsetV2,
      compressionId: compressionId,
    );
  }

  Future<Vault> _decryptAndParse({
    required Uint8List bytes,
    required SecureBytes passphrase,
    required int headerLength,
    required int nonceOffset,
    required int ciphertextLenOffset,
    required int compressionId,
  }) async {
    final view = ByteData.sublistView(bytes);
    if (bytes[VaultFormat.kdfIdOffset] != VaultFormat.kdfIdArgon2id) {
      throw InvalidVaultFormatException('unsupported KDF_ID');
    }
    if (bytes[VaultFormat.aeadIdOffset] != VaultFormat.aeadIdXChaCha20Poly1305) {
      throw InvalidVaultFormatException('unsupported AEAD_ID');
    }
    final params = Argon2idParams.decode(Uint8List.fromList(
      Uint8List.sublistView(bytes, VaultFormat.kdfParamsOffset,
          VaultFormat.kdfParamsOffset + VaultFormat.kdfParamsLength),
    ));
    final salt = Uint8List.fromList(Uint8List.sublistView(
      bytes, VaultFormat.saltOffset,
      VaultFormat.saltOffset + VaultFormat.saltLength,
    ));
    final nonce = Uint8List.fromList(Uint8List.sublistView(
      bytes, nonceOffset, nonceOffset + VaultFormat.nonceLength,
    ));
    final ctLen = view.getUint64(ciphertextLenOffset);
    if (bytes.length != headerLength + ctLen + VaultFormat.tagLength) {
      throw InvalidVaultFormatException('CIPHERTEXT_LEN mismatch');
    }
    final header = Uint8List.fromList(Uint8List.sublistView(bytes, 0, headerLength));
    final ctWithTag = Uint8List.fromList(Uint8List.sublistView(bytes, headerLength));

    final masterKey = await _argon.deriveKey(
      password: passphrase, salt: salt, params: params,
    );
    try {
      final dataKeyBytes = await Hkdf.deriveSha256(
        ikm: masterKey, salt: salt,
        info: Uint8List.fromList(VaultFormat.hkdfInfoData.codeUnits),
      );
      final dataKey = SecureBytes.fromList(dataKeyBytes);
      try {
        final Uint8List plaintext;
        try {
          plaintext = await _aead.decrypt(
            key: dataKey, nonce: nonce, ciphertextWithTag: ctWithTag, aad: header,
          );
        } on c.SecretBoxAuthenticationError {
          throw WrongPassphraseException();
        }
        final json = compressionId == VaultFormat.compressionIdZstd
            ? Compression.zstdDecode(plaintext)
            : plaintext;
        final decoded = VaultCodec.decodeJson(json);
        if (decoded is! Map) {
          throw InvalidVaultFormatException('decrypted payload not a JSON object');
        }
        return Vault.fromJson(decoded.cast<String, Object?>());
      } finally {
        dataKey.dispose();
      }
    } finally {
      masterKey.dispose();
    }
  }
}
```

- [ ] **Step 2: Test compatibilità v1**

`packages/forthaven_core/test/vault/vault_v1_compat_test.dart`:

```dart
import 'dart:io';
import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

void main() {
  test('v1 golden file from M1 still decodes correctly with v2 reader', () async {
    final bytes = await File(
      'packages/forthaven_core/test/vault/golden/vault_v1_canonical.haven',
    ).readAsBytes();
    final v = await VaultReader().decode(
      bytes: bytes,
      passphrase: SecureBytes.fromList('canonical-passphrase'.codeUnits),
    );
    expect(v.vaultId, equals('canonical'));
  });
}
```

- [ ] **Step 3: Aggiornare i test esistenti che assumevano v1**

- `vault_reader_test.dart` "rejects unsupported FORMAT_VER" — patcha a 99 (non a 2 ora valido).
- `vault_tamper_test.dart` — aggiorna i metodi che usano `VaultFormat.headerLength` e `VaultFormat.ciphertextLenOffset` a `*V2` e `*V2`. Aggiungi un test che il flip su `COMPRESSION_ID` causa fallimento.
- `vault_downgrade_test.dart` — testa rifiuto di FORMAT_VER=0 e FORMAT_VER=999.
- `vault_writer_test.dart` — assertions sui field offset v2.

- [ ] **Step 4: Run tutti i test**

Run: `dart test`  (in `packages/forthaven_core/`)
Expected: tutti verdi, incluso il golden v1 che decodifica correttamente con il reader unificato.

- [ ] **Step 5: Aggiornare lo script regenerate del golden**

In `packages/forthaven_core/test/vault/golden/regenerate.dart` lasciare la generazione come **v1** (per garantire test di backward compat). Il test `vault_v1_compat_test.dart` ora valida che il reader v2 sa leggere v1.

- [ ] **Step 6: Generare anche un golden v2**

Aggiungere allo script `regenerate.dart` la generazione di un secondo file `vault_v2_canonical.haven` usando un `VaultWriter()` di default (compressione attiva). Aggiungere un test analogo a v1_compat per v2_canonical.

> Esegui regenerate.dart, committa entrambi i golden.

- [ ] **Step 7: Commit unico per Task 2+3+4+5**

```bash
git add packages/forthaven_core/lib/src/vault/ \
        packages/forthaven_core/lib/forthaven_core.dart \
        packages/forthaven_core/test/vault/
git commit -m "feat(vault): bump format to v2 with optional zstd compression"
```

---

## Task 6: Logica di merge LWW + tombstone

**Files:**
- Create: `packages/forthaven_core/lib/src/merge/merge_conflict.dart`
- Create: `packages/forthaven_core/lib/src/merge/merge_result.dart`
- Create: `packages/forthaven_core/lib/src/merge/vault_merger.dart`
- Modify: `packages/forthaven_core/lib/forthaven_core.dart`
- Create: `packages/forthaven_core/test/merge/vault_merger_test.dart`

- [ ] **Step 1: Tipi `MergeConflict` e `MergeResult`**

`merge_conflict.dart`:

```dart
import 'package:meta/meta.dart';

import '../model/entry.dart';

@immutable
final class MergeConflict {
  const MergeConflict({
    required this.entryId,
    required this.local,
    required this.remote,
    required this.reason,
  });

  final String entryId;
  final Entry local;
  final Entry remote;
  final String reason; // human-readable explanation

  @override
  bool operator ==(Object o) =>
      o is MergeConflict &&
      o.entryId == entryId &&
      o.local == local &&
      o.remote == remote &&
      o.reason == reason;

  @override
  int get hashCode => Object.hash(entryId, local, remote, reason);
}
```

`merge_result.dart`:

```dart
import 'package:meta/meta.dart';

import '../model/vault.dart';
import 'merge_conflict.dart';

@immutable
final class MergeResult {
  const MergeResult({
    required this.merged,
    required this.conflicts,
    required this.appliedFromRemote,
    required this.tombstonedFromRemote,
  });

  final Vault merged;
  final List<MergeConflict> conflicts;
  final int appliedFromRemote;
  final int tombstonedFromRemote;

  bool get hasConflicts => conflicts.isNotEmpty;
}
```

- [ ] **Step 2: Implementare `VaultMerger`**

`vault_merger.dart`:

```dart
import '../model/entry.dart';
import '../model/tombstone.dart';
import '../model/vault.dart';
import 'merge_conflict.dart';
import 'merge_result.dart';

/// Strategy for resolving entries that exist on both sides with different
/// (`updatedAt`, `version`) and neither dominates the other.
enum MergeStrategy {
  /// Keep the local entry; record a conflict.
  preferLocal,

  /// Keep the remote entry; record a conflict.
  preferRemote,

  /// Keep the local entry; do NOT record a conflict (silent local wins).
  forceLocal,
}

final class VaultMerger {
  VaultMerger({this.strategy = MergeStrategy.preferLocal});

  final MergeStrategy strategy;

  MergeResult merge({required Vault local, required Vault remote}) {
    final tombstoneIds = <String, DateTime>{
      for (final t in local.deletedTombstones) t.id: t.deletedAt,
      for (final t in remote.deletedTombstones)
        if (!_hasNewer(local.deletedTombstones, t)) t.id: t.deletedAt,
    };

    final entryById = <String, Entry>{
      for (final e in local.entries) e.id: e,
    };

    final conflicts = <MergeConflict>[];
    var applied = 0;
    var tombstoned = 0;

    for (final r in remote.entries) {
      final localEntry = entryById[r.id];
      if (tombstoneIds.containsKey(r.id)) continue; // dropped by tombstone
      if (localEntry == null) {
        entryById[r.id] = r;
        applied += 1;
        continue;
      }
      // LWW by (updatedAt, version).
      if (r.updatedAt.isAfter(localEntry.updatedAt) ||
          (r.updatedAt == localEntry.updatedAt && r.version > localEntry.version)) {
        entryById[r.id] = r;
        applied += 1;
      } else if (r.updatedAt.isBefore(localEntry.updatedAt) ||
          (r.updatedAt == localEntry.updatedAt && r.version < localEntry.version)) {
        // local already wins, do nothing
      } else {
        // identical (updatedAt, version) but content differs → conflict
        if (r != localEntry) {
          if (strategy == MergeStrategy.preferRemote) {
            entryById[r.id] = r;
            applied += 1;
          }
          if (strategy != MergeStrategy.forceLocal) {
            conflicts.add(MergeConflict(
              entryId: r.id,
              local: localEntry,
              remote: r,
              reason: 'concurrent edit at same updatedAt+version',
            ));
          }
        }
      }
    }

    // Apply remote tombstones not yet local.
    for (final t in remote.deletedTombstones) {
      if (!local.deletedTombstones.any((lt) => lt.id == t.id)) {
        tombstoned += 1;
      }
      entryById.remove(t.id);
    }

    final mergedEntries = entryById.values.toList(growable: false)
      ..sort((a, b) => a.id.compareTo(b.id));
    final mergedTombstones = <Tombstone>[
      for (final id in tombstoneIds.keys)
        Tombstone(id: id, deletedAt: tombstoneIds[id]!),
    ];

    return MergeResult(
      merged: Vault(
        schemaVersion: local.schemaVersion,
        vaultId: local.vaultId,
        createdAt: local.createdAt,
        updatedAt: DateTime.now().toUtc(),
        entries: mergedEntries,
        tags: local.tags, // tag merge: out of scope for M2 minimal merger
        relations: local.relations,
        deletedTombstones: mergedTombstones,
        settings: local.settings,
      ),
      conflicts: conflicts,
      appliedFromRemote: applied,
      tombstonedFromRemote: tombstoned,
    );
  }

  bool _hasNewer(List<Tombstone> tombs, Tombstone candidate) {
    for (final t in tombs) {
      if (t.id == candidate.id && t.deletedAt.isAfter(candidate.deletedAt)) {
        return true;
      }
    }
    return false;
  }
}
```

- [ ] **Step 3: Test del merger**

Coverage minimo:
- merge di vault identici → no conflitti, no entry applicate.
- entry remote nuova → applicata.
- entry remote più recente → sovrascrive locale.
- entry locale più recente → resta locale.
- entry concorrente con stesso (updatedAt, version) ma contenuto diverso → conflitto registrato.
- tombstone remoto vince su entry locale.
- tombstone locale vince su entry remota.
- strategia `preferRemote` risolve conflitti automaticamente.

- [ ] **Step 4: Export e commit**

Append a `forthaven_core.dart`:
```dart
export 'src/merge/merge_conflict.dart';
export 'src/merge/merge_result.dart';
export 'src/merge/vault_merger.dart';
```

```bash
git add packages/forthaven_core/lib/src/merge/ \
        packages/forthaven_core/lib/forthaven_core.dart \
        packages/forthaven_core/test/merge/
git commit -m "feat(merge): add VaultMerger with LWW and tombstone resolution"
```

---

## Task 7: `forthaven_persistence` — atomic write + backup

**Files:**
- Create: `packages/forthaven_persistence/lib/src/atomic_writer.dart`
- Create: `packages/forthaven_persistence/lib/src/vault_file.dart`
- Modify: `packages/forthaven_persistence/lib/forthaven_persistence.dart`
- Create: `packages/forthaven_persistence/test/atomic_writer_test.dart`
- Create: `packages/forthaven_persistence/test/vault_file_test.dart`

- [ ] **Step 1: `AtomicWriter`**

`packages/forthaven_persistence/lib/src/atomic_writer.dart`:

```dart
import 'dart:io';
import 'dart:typed_data';

/// Atomic file writer: write to tempfile in same directory, fsync,
/// rename over destination. On Windows the rename is not atomic across
/// volumes; document at API level.
abstract final class AtomicWriter {
  static Future<void> write(File destination, Uint8List bytes) async {
    final dir = destination.parent;
    final tmp = File('${destination.path}.tmp.${DateTime.now().microsecondsSinceEpoch}');
    final raf = await tmp.open(mode: FileMode.write);
    try {
      await raf.writeFrom(bytes);
      await raf.flush();
    } finally {
      await raf.close();
    }
    if (await destination.exists()) {
      // rename over existing target.
      await tmp.rename(destination.path);
    } else {
      await tmp.rename(destination.path);
    }
    // ensure directory entry persisted (best-effort on POSIX, no-op on others).
    await dir.create(recursive: true);
  }
}
```

- [ ] **Step 2: `VaultFile`**

`packages/forthaven_persistence/lib/src/vault_file.dart`:

```dart
import 'dart:io';
import 'dart:typed_data';

import 'atomic_writer.dart';

/// High-level file API for `.haven` files. Wraps atomic write and
/// rolling `.haven.bak` backup.
final class VaultFile {
  VaultFile(this.path);

  final String path;

  File get file => File(path);
  File get backupFile => File('$path.bak');

  Future<bool> exists() => file.exists();

  Future<Uint8List> read() async {
    if (!await file.exists()) {
      throw FileSystemException('vault file not found', path);
    }
    return file.readAsBytes();
  }

  /// Atomically replace the file. Before replacement, copy the current
  /// file (if any) to `<path>.bak`, overwriting any previous backup.
  Future<void> write(Uint8List bytes) async {
    if (await file.exists()) {
      await file.copy(backupFile.path);
    }
    await AtomicWriter.write(file, bytes);
  }

  Future<void> deleteBackup() async {
    if (await backupFile.exists()) {
      await backupFile.delete();
    }
  }
}
```

- [ ] **Step 3: Test**

`packages/forthaven_persistence/test/vault_file_test.dart` — testare:
- write su path inesistente crea il file
- write su path esistente crea `.haven.bak`
- read ritorna i bytes scritti
- file inesistente → `FileSystemException`
- backup contiene la versione precedente, non la corrente

`packages/forthaven_persistence/test/atomic_writer_test.dart` — testare:
- file scritto = bytes attesi
- file pre-esistente è sostituito
- nessun file `.tmp.*` orfano dopo write riuscita

Usa `Directory.systemTemp.createTempSync('forthaven_test_')` per isolamento.

- [ ] **Step 4: Wire export e commit**

Aggiorna `lib/forthaven_persistence.dart`:

```dart
export 'src/atomic_writer.dart';
export 'src/vault_file.dart';
```

```bash
git add packages/forthaven_persistence/
git commit -m "feat(persistence): add atomic write and rolling backup"
```

---

## Task 8: README + aggiornamento root README + CI update

**Files:**
- Create: `packages/forthaven_persistence/README.md`
- Modify: `README.md` (root)
- Modify: `.github/workflows/ci.yml` (aggiungere coverage gate per persistence)

- [ ] **Step 1: README persistence**

```markdown
# forthaven_persistence

Wrapper di file I/O atomico per `.haven`. Dipende da `forthaven_core`
e da `dart:io`. Per uso CLI/desktop/mobile.

## Quick start

```dart
import 'package:forthaven_core/forthaven_core.dart';
import 'package:forthaven_persistence/forthaven_persistence.dart';

Future<void> main() async {
  final vault = Vault.emptyAt(DateTime.now().toUtc(), vaultId: 'mio');
  final pwd = SecureBytes.fromList('passphrase'.codeUnits);
  final bytes = await VaultWriter().encode(
    vault: vault, passphrase: pwd, params: Argon2idParams.production(),
  );
  await VaultFile('mio.haven').write(bytes);
}
```

## Limitations

- `AtomicWriter.write` su Windows usa `File.rename`, che non è atomico
  cross-volume. Mantieni file e tempfile sullo stesso volume.
- Il backup `.haven.bak` è single-rolling (un solo file, sovrascritto).
```

- [ ] **Step 2: CI — estendere coverage gate**

Aggiungere nel job `check` di `.github/workflows/ci.yml` uno step di coverage anche per `forthaven_persistence`, e aggiungere ulteriore prefisso allo script di gate. Mantenere soglia 90% per crypto+vault e 80% per persistence (è I/O-pesante, alcuni rami difficili).

- [ ] **Step 3: Aggiornare il root README**

Aggiungere `forthaven_persistence` alla lista dei package nel README.

- [ ] **Step 4: Commit**

```bash
git add packages/forthaven_persistence/README.md README.md .github/workflows/ci.yml
git commit -m "docs(m2): add persistence README and extend CI coverage gate"
```

---

## Definition of Done — M2

- `dart analyze --fatal-infos` verde su tutto il workspace.
- `dart test` (sia in `forthaven_core` sia in `forthaven_persistence`) verde.
- Coverage ≥90% su `forthaven_core/lib/src/crypto/`, `forthaven_core/lib/src/vault/`, `forthaven_core/lib/src/merge/`.
- Coverage ≥80% su `forthaven_persistence/lib/src/`.
- File golden `vault_v1_canonical.haven` continua a decodificare correttamente con il reader unificato.
- Nuovo file golden `vault_v2_canonical.haven` esiste, decodifica corretta.
- `dart run scripts/bench_argon2.dart` continua a funzionare.
- README di forthaven_persistence presente.
- Nessun `TODO` in codice. Nessun `print/debugPrint` con dati sensibili.
- Eventuali ADR creati durante M2 in stato `accepted`.

A fine M2: report al user con coverage, lista commit, eventuali ADR. **Non iniziare M3 senza OK esplicito.**
