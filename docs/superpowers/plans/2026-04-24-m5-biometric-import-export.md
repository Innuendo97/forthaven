# M5 Biometric + Import/Export + Change Passphrase — Implementation Plan

> **Per chi apre una nuova sessione di Claude Code:** invoca `superpowers:using-superpowers`, poi `superpowers:executing-plans`.

**Goal:** abilitare lo sblocco biometrico locale (Windows Hello / Touch ID / Face ID / Android BiometricPrompt), consentire export/import di vault completi o subset cifrati con passphrase one-time, e implementare il cambio passphrase con re-cifratura atomica del file. Estendere la sezione Settings (S12) con tutte le sezioni VAULT, SBLOCCO, TRASFERIMENTO. Bump del formato file a `FORMAT_VER=3` per supportare il blocco biometrico opzionale.

**Prerequisiti:**
- M4 completata e committata. CRUD entries funzionante, vault eseguibile e modificabile.
- `git status` su `develop` pulito, build verde su tutti i package.
- Su Windows: Windows Hello configurato sul device dell'utente; su macOS Touch ID; su Android: BiometricPrompt disponibile.

**Documenti da rileggere:**
1. `CLAUDE.md`.
2. `utils/FORTHAVEN_DESIGN.md` §4.2 (derivazione chiavi), **§4.5 (biometric quick-unlock — fondamentale)**, §4.7 (threat model), §11.4 (anti-pattern: master key mai su disco in chiaro).
3. `utils/FORTHAVEN_WIREFRAMES_USECASE.md` — S02.c (biometric setup nel wizard), S03 (unlock biometric), S12 (settings completi), uso case fasi 7–8 e 25.
4. `forthaven/docs/superpowers/specs/2026-04-24-m1-crypto-foundation-design.md` §5 (formato file v1) e plan M2 (formato v2 con compression byte) per estendere a v3.
5. `forthaven/DECISIONS/0001-omit-header-hmac.md`.
6. Memorie utente.

**Architettura:** plug `local_auth` dentro `forthaven_platform/` per implementazione reale di `BiometricCapability`. `flutter_secure_storage` con biometric-gated storage per `random_bio_key`. Estensione `forthaven_core/vault_format.dart` con `FORMAT_VER=3`: header v3 = header v2 + 1 byte `BIO_FLAG` + 8 byte `BIO_BLOCK_LEN` (uint64 BE) + N byte `BIO_BLOCK` opzionale. `BIO_BLOCK` contiene `nonce_bio (24) || wrapped_master_with_tag (32+16=48)` cifrato con `bio_wrapping_key` (HKDF da master_key, info `forthaven-bio-v1`). Reader v3 ignora `BIO_BLOCK` se `BIO_FLAG=0` o se l'unlock è via passphrase. Reader v3 gestisce sblocco biometrico se `BIO_FLAG=1` e `random_bio_key` recuperabile dal Keystore.

**Cose nuove in dependency:** `local_auth ^2.3.0`, `local_auth_windows ^1.0`, `local_auth_android ^1.0`, `local_auth_darwin ^1.4`. `flutter_secure_storage` è già in M3.

---

## Open questions — brainstormare a inizio sessione

1. **FORMAT_VER bump a 3 vs flag opt-in dentro v2**: in v2 c'è 1 byte di reserved nei `KDF_PARAMS`. Si potrebbe usare quello per `BIO_FLAG` senza bump. Ma richiede di ridefinire la sintassi degli ultimi 4 byte di KDF_PARAMS, il che è già un format change. **Proposta: bump pulito a v3** con sezione bio chiaramente separata. Confermare.
2. **Wrapped_master cifrato con XChaCha20-Poly1305 a sé stante**: `wrapped_master = encrypt(bio_wrapping_key, nonce_bio, master_key, aad=header_v3_without_bio_block)`. Se l'attaccante manomette il bio block, AEAD fallisce. Confermare.
3. **Biometric su Linux**: nessun supporto OS. `local_auth` ritorna `isAvailable=false`. La feature è per-piattaforma. UI deve degradare elegantemente. Confermare.
4. **Storage `random_bio_key` chiave**: nome univoco per vault: `forthaven_bio_<sha256(path)>`. Evita collisioni se l'utente ha più vault con bio attivato. Confermare.
5. **Cambio passphrase**: re-encrypt completo + nuovo `.haven.bak` (vecchio file). Il `random_bio_key` resta valido perché la `master_key` cambia ma il `wrapped_master` viene ricalcolato. Confermare.
6. **Export subset `.haven.export.json.enc`**: formato proprietario, header semplificato (`MAGIC="FRTHEXPT"`, FORMAT_VER, KDF_PARAMS, SALT, NONCE, CT, TAG; AEAD AAD = header). Non riusa `.haven` perché non è un vault completo (è un payload JSON con N entries serializzate). Confermare.

---

## File Structure

**Nuovi/modificati `forthaven_core`:**
- `lib/src/vault/vault_format.dart` — costanti v3 (BIO_FLAG, BIO_BLOCK)
- `lib/src/vault/vault_writer.dart` — opzione `bioBlock: BioBlock?`
- `lib/src/vault/vault_reader.dart` — supporto v3 + dispatch unlock passphrase vs bio
- `lib/src/vault/bio_block.dart` (nuovo) — wrap/unwrap master_key con bio_wrapping_key
- `lib/src/export/export_format.dart` — costanti formato export
- `lib/src/export/export_writer.dart`, `lib/src/export/export_reader.dart`
- Test: `test/vault/vault_v3_test.dart`, `test/vault/bio_block_test.dart`, `test/export/`

**Nuovi/modificati `forthaven_platform`:**
- `lib/src/biometric/biometric_capability.dart` — implementazione reale via `local_auth`
- `lib/src/biometric/bio_key_store.dart` — wrapper attorno a `flutter_secure_storage` con biometric-gated access
- Test (con mock `local_auth`)

**Nuovi/modificati app:**
- `lib/services/biometric_unlock_service.dart` — orchestrazione bio unlock end-to-end
- `lib/services/import_export_service.dart`
- `lib/services/change_passphrase_service.dart`
- `lib/screens/settings/sections/` — `vault_section.dart`, `unlock_section.dart`, `transfer_section.dart`
- `lib/screens/settings/change_passphrase_screen.dart`
- `lib/screens/settings/import_screen.dart`
- `lib/screens/settings/export_screen.dart`
- `lib/screens/create/create_biometric_screen.dart` — sostituire stub M3 con flusso reale
- `lib/screens/unlock/unlock_screen.dart` — abilitare CTA biometric quando disponibile

---

## Task 1: Bump formato a v3 con BioBlock opzionale

**Files:**
- Modify: `packages/forthaven_core/lib/src/vault/vault_format.dart`
- Create: `packages/forthaven_core/lib/src/vault/bio_block.dart`
- Modify: `packages/forthaven_core/lib/src/vault/vault_writer.dart`
- Modify: `packages/forthaven_core/lib/src/vault/vault_reader.dart`
- Create: `packages/forthaven_core/test/vault/vault_v3_test.dart`
- Create: `packages/forthaven_core/test/vault/bio_block_test.dart`
- Create: `packages/forthaven_core/test/vault/golden/vault_v3_canonical.haven`

Layout v3 header (105 byte):

```
Offset  Size  Field
0       8     MAGIC
8       2     FORMAT_VER = 3
10      1     KDF_ID
11      16    KDF_PARAMS
27      32    SALT
59      1     AEAD_ID
60      1     COMPRESSION_ID  (eredita v2)
61      24    NONCE
85      8     CIPHERTEXT_LEN
93      1     BIO_FLAG  (0 = no bio, 1 = bio block follows)
94      8     BIO_BLOCK_LEN  (uint64 BE; 0 if BIO_FLAG=0)
102     N     CIPHERTEXT
102+N   16    TAG
102+N+16  M     BIO_BLOCK (M = BIO_BLOCK_LEN)
```

Header total v3 = 102 byte. Bio block dopo TAG.

`BIO_BLOCK` = `nonce_bio (24) || wrapped_master (32) || bio_tag (16)`. Wrapped master cifrato con `bio_wrapping_key = HKDF-SHA256(master_key, salt=SALT, info="forthaven-bio-v1", L=32)`. AAD del bio AEAD = i primi 102 byte dell'header (esclude bio_block stesso, include bio_flag e bio_block_len).

Implementazione `bio_block.dart`:

```dart
class BioBlock {
  BioBlock({required this.nonceBio, required this.wrappedMaster, required this.tag});
  final Uint8List nonceBio; // 24
  final Uint8List wrappedMaster; // 32
  final Uint8List tag; // 16

  Uint8List toBytes() => Uint8List.fromList([...nonceBio, ...wrappedMaster, ...tag]);

  static BioBlock fromBytes(Uint8List b) {
    if (b.length != 24 + 32 + 16) {
      throw FormatException('bio block must be 72 bytes, got ${b.length}');
    }
    return BioBlock(
      nonceBio: Uint8List.sublistView(b, 0, 24),
      wrappedMaster: Uint8List.sublistView(b, 24, 56),
      tag: Uint8List.sublistView(b, 56, 72),
    );
  }
}

class BioWrapper {
  static Future<BioBlock> wrap({
    required SecureBytes masterKey,
    required SecureBytes bioKey,
    required Uint8List salt,
    required Uint8List headerForAad,
    Random? random,
  }) async {
    final rng = random ?? Random.secure();
    final nonce = Uint8List(24);
    for (var i = 0; i < 24; i++) nonce[i] = rng.nextInt(256);
    final bioWrappingKeyBytes = await Hkdf.deriveSha256(
      ikm: masterKey, salt: salt,
      info: Uint8List.fromList('forthaven-bio-v1'.codeUnits),
    );
    final bioWrappingKey = SecureBytes.fromList(bioWrappingKeyBytes);
    try {
      final ctTag = await XChaCha20Poly1305().encrypt(
        key: bioWrappingKey,
        nonce: nonce,
        plaintext: masterKey.bytes,
        aad: headerForAad,
      );
      // ctTag is 32+16 = 48 bytes
      return BioBlock(
        nonceBio: nonce,
        wrappedMaster: Uint8List.sublistView(ctTag, 0, 32),
        tag: Uint8List.sublistView(ctTag, 32),
      );
    } finally {
      bioWrappingKey.dispose();
    }
  }

  static Future<SecureBytes> unwrap({
    required BioBlock bioBlock,
    required SecureBytes bioKey,        // random_bio_key from Keystore
    required SecureBytes derivedMasterFromKDF, // not used: bio unlock doesn't derive from passphrase
    required Uint8List salt,
    required Uint8List headerForAad,
  }) async {
    // To unwrap we need bio_wrapping_key, which is derived from master_key.
    // But we don't have master_key yet — that's exactly what we're trying to recover.
    // Here's the actual flow:
    //  1) bio_wrapping_key = HKDF(master_key, salt, "forthaven-bio-v1")
    //  2) wrapped_master = AEAD_encrypt(bio_wrapping_key, master_key)
    //  3) random_bio_key (from Keystore) is used as additional entropy:
    //     actual encryption key = HKDF(bio_wrapping_key, salt=random_bio_key, info="...")
    //
    // CORRECTION: see design §4.5. Re-read it carefully and reconcile
    // before implementing. The design says:
    //   "wrapped_master = XChaCha20(random_bio_key, nonce_bio, master_key)"
    // i.e. random_bio_key IS the AEAD key that wraps master_key directly.
    // bio_wrapping_key (HKDF from master_key) is then what cifra il
    // *blocco* nel file (cioè cifra wrapped_master + nonce_bio insieme).
    // Sono due livelli annidati. Re-implementare di conseguenza.
    throw UnimplementedError('see comment above; implement after re-reading §4.5');
  }
}
```

> ⚠️ **Stop nel task**: la sequenza di derivazione di §4.5 è sottile. Prima di scrivere altro codice, leggi §4.5 al-pied-della-lettera, scrivi su un foglio i tre attori (`master_key`, `random_bio_key`, `bio_wrapping_key`), traccia chi cifra cosa, traccia cosa è salvato sul file vs cosa è nel Keystore, e poi proponi all'utente un ADR `0002-biometric-key-hierarchy.md` che formalizzi la pipeline esatta. **Non procedere senza l'OK dell'utente sull'ADR.**

Test attesi (dopo OK ADR):
- `wrap` + `unwrap` round-trip ricostruisce `master_key`.
- Tampering di `wrapped_master` → fallimento autenticazione.
- Tampering del file header → fallimento autenticazione anche del bio block (AAD).
- `random_bio_key` sbagliata → fallimento.

Commit dopo ADR + impl + test:
```
feat(vault): bump format to v3 with optional biometric block (ADR 0002)
```

---

## Task 2: Implementare BiometricCapability reale

**Files:**
- Modify: `packages/forthaven_platform/pubspec.yaml` (aggiungere `local_auth`)
- Modify: `packages/forthaven_platform/lib/src/biometric/biometric_capability.dart`
- Create: `packages/forthaven_platform/lib/src/biometric/bio_key_store.dart`
- Test: con mock di `LocalAuthentication`

```dart
class BiometricCapability {
  static Future<bool> isAvailable() async {
    final auth = LocalAuthentication();
    final supported = await auth.isDeviceSupported();
    if (!supported) return false;
    final available = await auth.canCheckBiometrics;
    if (!available) return false;
    final biometrics = await auth.getAvailableBiometrics();
    return biometrics.isNotEmpty;
  }

  static Future<bool> authenticate({required String reason}) async {
    final auth = LocalAuthentication();
    return auth.authenticate(
      localizedReason: reason,
      options: const AuthenticationOptions(
        biometricOnly: true,
        stickyAuth: true,
        sensitiveTransaction: true,
      ),
    );
  }
}
```

`BioKeyStore`:

```dart
class BioKeyStore {
  BioKeyStore({this.storage = const FlutterSecureStorage()});
  final FlutterSecureStorage storage;

  static AndroidOptions get _androidOptions => const AndroidOptions(
    encryptedSharedPreferences: true,
  );
  static IOSOptions get _iosOptions => const IOSOptions(
    accessibility: KeychainAccessibility.unlocked_this_device,
  );

  String _keyName(String vaultPath) {
    final h = sha256.convert(utf8.encode(vaultPath)).toString().substring(0, 16);
    return 'forthaven_bio_$h';
  }

  Future<void> store(String vaultPath, Uint8List bioKey) async {
    await storage.write(
      key: _keyName(vaultPath),
      value: base64Encode(bioKey),
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
  }

  Future<Uint8List?> retrieve(String vaultPath) async {
    final s = await storage.read(
      key: _keyName(vaultPath),
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
    if (s == null) return null;
    return Uint8List.fromList(base64Decode(s));
  }

  Future<void> remove(String vaultPath) async {
    await storage.delete(key: _keyName(vaultPath));
  }
}
```

Test con `flutter_secure_storage` mockato.

Commit: `feat(platform): implement BiometricCapability and BioKeyStore`

---

## Task 3: BiometricUnlockService (app level orchestration)

**Files:**
- Create: `lib/services/biometric_unlock_service.dart`
- Test

API:
- `enable(vaultPath, masterKey, salt, bioBlockHeaderForAad)` → genera random_bio_key 32 byte CSPRNG, autentica via biometric, scrive in BioKeyStore, ritorna `BioBlock` da scrivere nel file
- `unlock(vaultPath, file_bytes)` → legge BIO_BLOCK dal file, autentica via biometric, recupera random_bio_key da BioKeyStore, decifra wrapped_master, ottiene master_key
- `disable(vaultPath)` → cancella random_bio_key da Keystore, BIO_FLAG → 0 sul file

Commit: `feat(services): add BiometricUnlockService orchestrating bio enable/unlock/disable`

---

## Task 4: Wizard S02.c create biometric — flusso reale

**Files:**
- Modify: `lib/screens/create/create_biometric_screen.dart`

Flusso:
1. Verifica `BiometricCapability.isAvailable()`.
2. Se sì: mostra "Attiva sblocco biometrico" + "Salta".
3. Su tap "Attiva": chiama `BiometricCapability.authenticate(reason: 'Conferma biometric per setup')`.
4. Genera random_bio_key, salvalo in BioKeyStore con vaultPath (verrà finalizzato dopo creazione file in S02.d).
5. Aggiorna `CreateWizardState.biometricEnabled = true`.

S02.d (create_file_screen) modifica: dopo aver creato il vault, se `biometricEnabled`, chiama `BiometricUnlockService.enable(...)` e include `BioBlock` nel `VaultWriter().encode(bioBlock: ...)`.

Commit: `feat(screen): wire biometric setup into create wizard (S02.c, S02.d)`

---

## Task 5: S03 Unlock — abilitare CTA biometric

**Files:**
- Modify: `lib/screens/unlock/unlock_screen.dart`

Logica:
- Su mount: legge i bytes del file vault, ispeziona `BIO_FLAG` dell'header v3.
- Se BIO_FLAG=1 e `BiometricCapability.isAvailable()` → CTA "Usa biometric" visibile sopra il separatore.
- Tap → `BiometricUnlockService.unlock(vaultPath, fileBytes)` → su success: `vaultProvider.notifier.setUnlocked(vault, path, masterKey)` (con masterKey da bio).
- Fallimento bio → fallback automatico al campo passphrase senza penalità (no lockout).

Commit: `feat(screen): enable biometric CTA in unlock screen (S03)`

---

## Task 6: Cambio passphrase

**Files:**
- Create: `lib/services/change_passphrase_service.dart`
- Create: `lib/screens/settings/change_passphrase_screen.dart`
- Test

Service:
```dart
class ChangePassphraseService {
  Future<void> changePassphrase({
    required String vaultPath,
    required Vault currentVault,
    required SecureBytes oldPassphrase,
    required SecureBytes newPassphrase,
    required Argon2idParams newParams,
    BioBlock? newBioBlock, // se bio era abilitata
  }) async {
    // 1. Re-encrypt with new passphrase + new salt + new nonce.
    final newBytes = await VaultWriter().encode(
      vault: currentVault,
      passphrase: newPassphrase,
      params: newParams,
    );
    // 2. Atomic write: VaultFile.write copia automaticamente in .haven.bak.
    await VaultFile(vaultPath).write(newBytes);
    // 3. Dispose old passphrase.
    oldPassphrase.dispose();
    // 4. Update bio block if needed (re-wrap master_key).
    // 5. Update Keystore entry if path changed.
  }
}
```

UI screen S12 sub:
- Step 1: input passphrase corrente (verifica re-derivazione)
- Step 2: input nuova passphrase + conferma + entropy meter
- Step 3: ricalibra Argon2 (riusa `Argon2Calibrator` da M3) con conferma esplicita se entropy < 60 bit
- Step 4: progress overlay durante re-encrypt
- Step 5: success → dispose passphrases → mostra info "Vecchio file salvato come .haven.bak"

Commit: `feat(settings): add change-passphrase flow with re-encryption and backup`

---

## Task 7: Export — vault completo + subset cifrato

**Files:**
- Create: `lib/services/import_export_service.dart`
- Create: `packages/forthaven_core/lib/src/export/export_format.dart`
- Create: `packages/forthaven_core/lib/src/export/export_writer.dart`
- Create: `packages/forthaven_core/lib/src/export/export_reader.dart`
- Create: `lib/screens/settings/export_screen.dart`
- Test

Formato `.haven.export.json.enc`:
```
MAGIC          8   "FRTHEXPT"
FORMAT_VER     2   uint16 BE = 1
KDF_PARAMS     16  m|t|p|reserved
SALT           32  random
NONCE          24  random
CT_LEN         8   uint64 BE
CIPHERTEXT     N   AEAD output (subset JSON)
TAG            16  Poly1305

Header total = 90 bytes. AAD = full header.
```

Subset JSON:
```json
{
  "exported_at": "...",
  "source_vault_id": "ulid",
  "entries": [Entry...],
  "tags": [Tag...]
}
```

Service:
- `exportFullVault(path, vault, passphrase)` → semplicemente `File(path).copy(...)` del vault corrente (non re-encrypt, è una copia binaria)
- `exportSubset(path, vault, entryIds, oneTimePassphrase)` → costruisce subset JSON, chiama ExportWriter
- `importVault(path, passphrase)` → apre file, dispatcha su MAGIC: se "FORTHVEN" → VaultReader; se "FRTHEXPT" → ExportReader → ritorna entries da mergere nel vault corrente
- `importMerge(currentVault, importedEntries)` → usa `VaultMerger` (introdotto in M2) per applicare le entries, ritorna `MergeResult`

UI export screen S12:
- Radio: Esporta tutto vault / Esporta entries selezionate
- Se subset: lista entries con checkbox + selettore tag
- Input passphrase one-time + entropy meter
- CTA "Esporta" → file_selector save dialog

UI import screen S12:
- File picker
- Auto-detect formato (full vs subset) tramite MAGIC
- Input passphrase
- Anteprima entries trovate
- CTA "Importa" → mostra MergeResult (X entries nuove, Y aggiornate, Z conflitti); conflitti vanno mostrati con UI di scelta locale/remoto (riusa `MergeConflict.local` e `.remote`)

Commit: `feat(export): add full vault copy and encrypted subset export/import`

---

## Task 8: Settings completo (S12)

**Files:**
- Modify: `lib/screens/settings/settings_screen.dart`
- Create: `lib/screens/settings/sections/vault_section.dart`
- Create: `lib/screens/settings/sections/unlock_section.dart`
- Create: `lib/screens/settings/sections/transfer_section.dart`

Sezioni complete come da S12 wireframe:

**VAULT**:
- File path (read-only, click → "Mostra in Explorer/Finder")
- "Cambia passphrase" → naviga a change_passphrase_screen
- "Re-cifra (Calibra)" → mantiene passphrase, ricalibra Argon2 e re-encrypt

**SBLOCCO**:
- Toggle "Sblocco biometrico" (se disponibile)
  - On: enable flow (autenticazione + scrive BIO_BLOCK)
  - Off: disable flow (rimuove BIO_BLOCK + cancella Keystore)
- Auto-lock select (60/300/900/3600/mai)
- Clipboard auto-clear select

**TRASFERIMENTO**:
- Export copia (full vault) → export_screen full mode
- Export cifrato (subset) → export_screen subset mode
- Import → import_screen
- "QR Bridge invia/ricevi" → naviga a M7 placeholder (M5 lascia bottoni disabilitati con tooltip "Disponibile in M7")

**INTERFACCIA**:
- Tema (Scuro / Chiaro auto)
- Dimensione testo (Piccolo / Medio / Grande)

**AVANZATE**:
- "Decoy vault" toggle (placeholder M6)
- "Mostra parametri crittografici" → modal con KDF_PARAMS, SALT (hex), AEAD type

**INFO**:
- Versione + commit hash
- Licenza
- Threat model link (placeholder M8)

CTA bottom: "🔒 Chiudi e blocca vault"

Commit: `feat(settings): complete S12 with VAULT, SBLOCCO, TRASFERIMENTO sections`

---

## Task 9: FLAG_SECURE Android implementation

**Files:**
- Modify: `packages/forthaven_platform/lib/src/secure_window/flag_secure.dart`
- Modify: `android/app/src/main/kotlin/.../MainActivity.kt` (se l'app non è ancora stata strutturata per Android: bootstrap minimo)

Implementare il MethodChannel reale:
- Android: `getWindow().setFlags(FLAG_SECURE, FLAG_SECURE)` su `enable()`, clear su `disable()`
- iOS: imposta `isProtectedDataAvailable` listener; abilita un overlay scuro su `applicationWillResignActive`
- Desktop: no-op

Hook globale: `app.dart` chiama `FlagSecure.enable()` quando `vaultProvider.state is VaultUnlocked`, `disable()` quando `VaultLocked`.

Commit: `feat(platform): implement FLAG_SECURE on Android and overlay protection on iOS`

---

## Task 10: Verifica finale + report

- [ ] `flutter analyze`, `flutter test`, `dart test` su tutti i package: verdi.
- [ ] Test manuale end-to-end:
  - Crea vault → abilita bio → lock → unlock via bio → ✓
  - Crea vault → cambia passphrase → unlock con nuova → vecchio file backupato in .haven.bak ✓
  - Esporta subset di 3 entries con passphrase one-time → importa su un secondo vault → merge senza conflitti ✓
  - Disabilita bio → riapri → CTA biometric scomparso, BIO_FLAG=0 nel file ✓
- [ ] Verifica visiva FLAG_SECURE su Android (recents non mostrano contenuto).
- [ ] Report al user con: ADR creati (almeno 0002 per gerarchia chiavi bio), commit, screenshots opzionali.

**Non iniziare M6 senza OK esplicito.**

---

## Definition of Done — M5

- Sblocco biometrico funzionante su almeno una piattaforma (Windows Hello su Windows, Touch ID su macOS, BiometricPrompt su Android).
- Cambio passphrase con re-encrypt atomico e backup.
- Export/Import vault completo e subset cifrato.
- FLAG_SECURE attivo su Android quando vault unlocked.
- Settings S12 completo per VAULT/SBLOCCO/TRASFERIMENTO sezioni.
- Formato file v3 documentato (aggiornare il design spec di M1 + creare ADR 0002 per gerarchia chiavi biometrico).
- Backward compat: vault v1 e v2 esistenti continuano ad aprirsi correttamente.
- ADR 0002 in stato accepted.
- Tutti i test verdi.
- Nessun TODO. Nessun print/debugPrint con segreti.

A fine M5: report al user con coverage, commit, ADR. **Non iniziare M6 senza OK esplicito.**
