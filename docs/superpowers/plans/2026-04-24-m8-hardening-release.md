# M8 Hardening, Benchmark, Build Pipeline, Release — Implementation Plan

> **Per chi apre una nuova sessione di Claude Code:** invoca `superpowers:using-superpowers`, poi `superpowers:executing-plans`.

**Goal:** chiudere il ciclo verso v1.0 pubblica. Threat model review finale, benchmark Argon2 su device target reali, fuzzing del parser file, build pipeline cross-platform (Windows MSIX, macOS DMG notarized, Linux AppImage + .deb, Android APK + AAB, iOS IPA), documentazione pubblica (`README.md` definitivo, `SECURITY.md`, `THREAT_MODEL.md`), code signing dove possibile.

**Prerequisiti:**
- M1–M7 completate. App funzionalmente completa.
- Branch `develop` pulito, build verde.
- Account/keystore disponibili (chiedere all'utente):
  - Windows: certificato code signing (opzionale per v1; possibile usare self-signed con warning utente)
  - macOS: Apple Developer ID + notarization credentials
  - Linux: GPG key per firma del repository
  - Android: keystore JKS per firma APK/AAB
  - iOS: Apple Developer + provisioning profile (opzionale per v1: TestFlight basta)

**Documenti da rileggere:**
1. `CLAUDE.md`.
2. `utils/FORTHAVEN_DESIGN.md` §4.7 (threat model), §4.8 (audit hygiene), §8 M8, §10 (build matrix), §11 (linee guida agent), §12 (rischi noti), §13 (estensioni future).
3. Tutti i plan precedenti M1–M7 + ADR finora creati (`DECISIONS/`).
4. `brand/FORTHAVEN_BRAND.md` per tone-of-voice del README pubblico.
5. Memorie utente.

**Architettura M8:** non aggiunge codice di prodotto significativo; consolida, certifica, distribuisce. La maggior parte del lavoro è fuori del codice (CI/CD, packaging, signing, docs).

---

## Open questions — brainstormare a inizio sessione

1. **Code signing v1**: l'utente ha già certificati o procediamo con builds non firmate (warning utente al primo run)? **Proposta**: documentare entrambi i path; per v1 release, accettare unsigned per Linux/Windows/Android sideload, signed solo per macOS/iOS dove l'OS lo richiede.
2. **Distribuzione canali**: GitHub Releases obbligatorio, Homebrew tap / Winget / F-Droid opzionali a scelta dell'utente. Non automatizziamo l'ingestion in store esterni — script `release.sh` produce gli artifacts, l'utente decide cosa pubblicare. Confermare.
3. **Fuzzing target**: input minimo: parser del formato file (`.haven` v1/v2/v3/v4) + parser del JSON deterministico + parser del QR protocol. **Proposta**: usare `package:test` con generazione random + corpus minimo committato. No `dart_fuzz` se richiede setup pesante. Confermare.
4. **Benchmark device target**: l'utente fornisce device fisici per misure? Almeno un Android low-end + un PC. Se no, documentiamo solo i numeri della macchina di sviluppo. Confermare.
5. **Reproducible builds**: design §10.2 dice "obiettivo, non bloccante per v1". M8 implementa solo `pubspec.lock` committato + script di build dockerizzati per Linux. Confermare.

---

## File Structure

**Documenti pubblici:**
- `README.md` (root) — riscrittura in EN per pubblicazione
- `README.it.md` — versione italiana
- `SECURITY.md` — disclosure policy + GPG key
- `THREAT_MODEL.md` — threat model esplicito (deriva da §4.7 + aggiornamenti)
- `CHANGELOG.md` — versione 1.0.0 + tutte le milestone
- `CONTRIBUTING.md` (opzionale)

**Build / release:**
- `scripts/build_all.sh` — orchestrator
- `scripts/build_windows.ps1` (PowerShell) — flutter build windows + msix package
- `scripts/build_macos.sh` — flutter build macos + create-dmg + notarize
- `scripts/build_linux.sh` — flutter build linux + AppImage + .deb + GPG sign
- `scripts/build_android.sh` — flutter build apk + appbundle + sign
- `scripts/build_ios.sh` — flutter build ios + xcodebuild archive + notarize
- `Dockerfile.linux` — riproducibilità Linux build
- `.github/workflows/release.yml` — trigger su tag `v*`
- `.github/scripts/checksum.sh` — sha256 di tutti gli artifact

**Test/fuzzing:**
- `packages/forthaven_core/test/fuzz/vault_format_fuzz_test.dart`
- `packages/forthaven_core/test/fuzz/qr_protocol_fuzz_test.dart`
- `packages/forthaven_core/test/fuzz/json_codec_fuzz_test.dart`
- `packages/forthaven_core/test/fuzz/corpus/` (file binari di test)

**Bench:**
- `scripts/bench_full.dart` — bench Argon2 + AEAD + JSON encode + write completo, multipli iterations

---

## Task 1: Threat Model finale (`THREAT_MODEL.md`)

**Files:**
- Create: `THREAT_MODEL.md`

Struttura:
1. Scope e assunzioni (cosa l'app protegge, cosa NO)
2. Asset (vault file, master_key, passphrase, biometric key, clipboard)
3. Adversaries (attaccante remoto, attaccante con accesso fisico al device sbloccato, attaccante con accesso al file ma non al device, attaccante con accesso al Keystore ma non al file, OS compromesso, coercizione legale)
4. Threats matrix (riprendi e aggiorna design §4.7)
5. Mitigations
6. Out of scope (OS compromesso, keylogger, hardware tampering)
7. Reporting vulnerabilities (link a SECURITY.md)

Tradurre dal italiano dell'analisi originale + aggiornare con tutto quanto introdotto in M5/M6/M7 (biometric key hierarchy, decoy vault deniability, QR Bridge session_key visibility).

Commit: `docs(security): add comprehensive THREAT_MODEL.md`

---

## Task 2: SECURITY.md

**Files:**
- Create: `SECURITY.md`

Contenuto:
- Disclosure policy (responsible disclosure window: 90 giorni)
- Email/contact (chiedere all'utente: email dedicata o GitHub Security Advisories)
- GPG public key (chiedere all'utente di generarne una se non ne ha; placeholder "TBD" inaccettabile, quindi rimuovere se l'utente non la fornisce)
- Range di versioni supportate
- Categoria di bug: P0 (key recovery, RCE), P1 (auth bypass, info leak), P2 (DoS), P3 (UX security)
- Scope: app + forthaven_core. Out of scope: dependency upstream (segnalare upstream).

Commit: `docs(security): add SECURITY.md disclosure policy`

---

## Task 3: README pubblico (EN + IT)

**Files:**
- Modify/replace: `README.md` (EN, principale)
- Create: `README.it.md`

`README.md` EN:
```markdown
# forthaven

A local-first encrypted personal vault. One file, your passphrase.
No accounts, no cloud, no network.

[Download v1.0.0](releases) · [Threat model](THREAT_MODEL.md) · [Security policy](SECURITY.md)

## What it is

forthaven stores passwords, secure notes, identities, cards, SSH keys, TOTP
seeds and small file blobs in a single encrypted file (`.haven`). The
file is the vault: copy it, back it up, carry it on a USB stick. No
server, no sync, no telemetry.

## Cryptography

- Argon2id for key derivation (calibrated per device, target ~1.5s).
- XChaCha20-Poly1305 for authenticated encryption.
- HKDF-SHA256 for sub-key derivation.
- Optional zstd compression of payload.
- Optional biometric quick-unlock (Windows Hello / Touch ID / BiometricPrompt).

[Detailed cryptographic design →](docs/superpowers/specs/2026-04-24-m1-crypto-foundation-design.md)

## Install

| Platform | Format | Download |
|----------|--------|----------|
| Windows 10/11 | MSIX or portable .zip | [latest release] |
| macOS 12+ | DMG (notarized) | [latest release] |
| Linux | AppImage / .deb | [latest release] |
| Android | APK (sideload) / Play AAB | [latest release] |
| iOS | TestFlight | [link] |

## Build from source

[...]

## License

MIT.
```

`README.it.md`: traduzione integrale.

Commit: `docs(readme): rewrite public README in EN and IT for v1.0.0`

---

## Task 4: CHANGELOG.md

**Files:**
- Create: `CHANGELOG.md`

```markdown
# Changelog

All notable changes to forthaven are documented here.
This project follows [Semantic Versioning](https://semver.org/).

## [1.0.0] — TBD (M8 release date)

First public release. Crypto foundation, full CRUD, biometric quick-unlock,
import/export, constellation graph, decoy vault, QR Bridge offline sync.

### Added

- M1: Crypto foundation (Argon2id, XChaCha20-Poly1305, HKDF, .haven format v1).
- M2: zstd compression, atomic write, vault merger, .haven format v2.
- M3: Flutter app shell, design system, welcome / create wizard / unlock screens.
- M4: CRUD entries (8 EntryKinds), password generator, TOTP, fuzzy search.
- M5: Biometric quick-unlock, change passphrase, encrypted import/export, .haven format v3.
- M6: Constellation force-directed graph, decoy vault, .haven format v4.
- M7: QR Bridge offline peer-to-peer sync.
- M8: Threat model, fuzzing, build pipeline, release artifacts.

### Architecture decisions

- ADR 0001 — omit HEADER_HMAC (AAD-only header authentication).
- ADR 0002 — biometric key hierarchy.
- ADR 0003 — decoy vault key derivation strategy.
- ADR 0004 — QR Bridge ECDH variant (if implemented).

### Security

- See SECURITY.md for disclosure policy.
- See THREAT_MODEL.md for the full threat model.

### Format compatibility

- Reader supports .haven v1, v2, v3, v4.
- Writer emits v3 by default (or v4 with decoy enabled).
```

Commit: `docs(changelog): add CHANGELOG with M1-M8 summary for v1.0.0`

---

## Task 5: Fuzzing — vault_format

**Files:**
- Create: `packages/forthaven_core/test/fuzz/vault_format_fuzz_test.dart`
- Create: `packages/forthaven_core/test/fuzz/corpus/.gitkeep`

Strategia: random byte buffer di lunghezza casuale → `VaultReader().decode(bytes, anyPassphrase)` → catch `Exception` e classifica. Nessun crash inaspettato è ammesso (StackOverflowError, OutOfMemoryError, AssertionError uncaught, range errors). Esegui 10000 iterazioni con seed fisso.

```dart
import 'dart:math';
import 'dart:typed_data';
import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

void main() {
  test('vault reader does not crash on random bytes', () async {
    final rng = Random(0xCAFE);
    final reader = VaultReader();
    final pwd = SecureBytes.fromList('any'.codeUnits);
    var crashes = 0;
    var rejects = 0;
    for (var i = 0; i < 10000; i++) {
      final len = rng.nextInt(2048);
      final bytes = Uint8List(len);
      for (var j = 0; j < len; j++) bytes[j] = rng.nextInt(256);
      try {
        await reader.decode(bytes: bytes, passphrase: SecureBytes.fromList(pwd.bytes));
      } on InvalidVaultFormatException { rejects++; }
        on UnsupportedFormatVersionException { rejects++; }
        on WrongPassphraseException { rejects++; }
        on FormatException { rejects++; }
        on RangeError { crashes++; }
        on StateError { crashes++; }
        on TypeError { crashes++; }
        on UnsupportedError { crashes++; }
        on Error { crashes++; }
    }
    pwd.dispose();
    expect(crashes, equals(0));
    expect(rejects, greaterThan(9000)); // > 90% rejected gracefully
  });
}
```

Aggiungi anche un corpus minimo: `corpus/empty.bin` (0 byte), `corpus/short_8.bin` (8 byte), `corpus/almost_magic.bin` (magic con 1 bit flip), `corpus/v1_truncated.bin`, `corpus/v3_no_bio_block.bin` etc. Test che itera sul corpus.

Commit: `test(fuzz): add vault format reader crash-free fuzzing`

---

## Task 6: Fuzzing — qr_protocol e json_codec

**Files:**
- Create: `packages/forthaven_core/test/fuzz/qr_protocol_fuzz_test.dart`
- Create: `packages/forthaven_core/test/fuzz/json_codec_fuzz_test.dart`

Stessa filosofia: random JSON-like inputs → decode senza crash; chunk JSON malformato → reject pulito.

Commit: `test(fuzz): add QR protocol and JSON codec fuzzing`

---

## Task 7: Bench finale + report

**Files:**
- Create: `scripts/bench_full.dart`

Esteso da `bench_argon2.dart` di M1:
- Argon2id presets (3 runs, min/median/max)
- AEAD encrypt/decrypt 1 KiB, 100 KiB, 10 MiB
- JSON encode/decode di vault con 100, 1000, 10000 entries
- Write+read end-to-end (con `forthaven_persistence`)

Output Markdown table salvato in `BENCHMARKS.md`.

Esegui sul device dell'utente. Se possibile, su un secondo device (Android low-end). Output committato.

Commit: `chore(bench): add full benchmark script and BENCHMARKS.md`

---

## Task 8: Build script — Windows

**Files:**
- Create: `scripts/build_windows.ps1`

PowerShell, esegue:
1. `flutter clean`
2. `flutter pub get`
3. `flutter build windows --release`
4. (Se cert disponibile) firma con signtool
5. Crea MSIX via `dart run msix:create` (richiede `msix ^3.16` in dev_deps)
6. Crea anche zip portable
7. Calcola sha256, scrive in `dist/CHECKSUMS.txt`

Output: `dist/forthaven-1.0.0-win-x64.msix`, `dist/forthaven-1.0.0-win-x64.zip`.

Test sul device dell'utente (Windows): esegui lo script, verifica che gli artifact siano prodotti e installabili.

Commit: `chore(build): add Windows build script (MSIX + portable zip)`

---

## Task 9: Build script — macOS, Linux, Android, iOS

**Files:**
- Create: `scripts/build_macos.sh`, `scripts/build_linux.sh`, `scripts/build_android.sh`, `scripts/build_ios.sh`
- Create: `Dockerfile.linux` per Linux build riproducibile

Stessa struttura del task 8, adattata per piattaforma:
- macOS: `flutter build macos --release` + create-dmg + notarytool xcrun
- Linux: `flutter build linux --release` + AppImage tool + dpkg-deb + GPG sign
- Android: `flutter build apk --release --split-per-abi` + `flutter build appbundle --release` + jarsigner
- iOS: `flutter build ipa --release` + xcrun altool

Per build che richiedono credenziali (signing, notarization), legge env vars (es. `MACOS_DEVELOPER_ID`, `ANDROID_KEYSTORE_PASSWORD`) e fallisce con messaggio chiaro se mancano. Documenta in README come configurare.

Esegui solo gli script per i quali l'utente ha credenziali.

Commit: `chore(build): add macOS, Linux, Android, iOS build scripts`

---

## Task 10: GitHub Actions release workflow

**Files:**
- Create: `.github/workflows/release.yml`

Trigger: `push: tags: ['v*']`.

Job per ogni piattaforma su runner appropriato:
- `windows-latest` → build_windows.ps1
- `macos-latest` → build_macos.sh
- `ubuntu-latest` → build_linux.sh
- `ubuntu-latest` (con Android SDK) → build_android.sh
- `macos-latest` → build_ios.sh

Final job: aggrega tutti gli artifact, calcola checksum, crea GitHub Release con assets, body dal CHANGELOG.

Commit: `chore(ci): add release workflow triggered by version tags`

---

## Task 11: Audit code hygiene (final pass)

**Files:** verifica su tutto il workspace.

Checklist:
- [ ] Nessun `print(`/`debugPrint(` rimasto con dati sensibili (grep CI già attivo).
- [ ] Nessun `TODO` / `FIXME` rimasto in codice.
- [ ] Nessun valore hardcoded di passphrase/key/salt anche in test (eccetto vettori RFC).
- [ ] Nessuna dipendenza di rete in pubspec (grep: `http|dio|websocket|grpc|firebase|sentry|amplitude|posthog`).
- [ ] Nessun `analytics`/`telemetry` SDK importato.
- [ ] `dart format --set-exit-if-changed .` verde.
- [ ] `dart analyze --fatal-infos` verde.
- [ ] `flutter analyze` verde.
- [ ] `flutter test` + `dart test` + integration tests verdi.
- [ ] `release` build su ogni piattaforma target completata (test manuale: lancio app, sblocco vault).
- [ ] Tutti gli ADR in `accepted` o `superseded`.

Commit: `chore(audit): final code hygiene pass for v1.0.0`

---

## Task 12: Tag e release

**Files:** nessuna modifica al codice.

```bash
git tag -a v1.0.0 -m "v1.0.0 — initial public release"
# git push --tags  # SOLO con OK esplicito utente
```

CI/CD release pipeline (Task 10) si attiva automaticamente quando il tag arriva su origin.

> ⚠️ **Stop**: NON pushare il tag senza OK esplicito dell'utente. La release pubblica è una decisione esplicita.

Report finale all'utente:
- Lista file di release prodotti localmente.
- Sommario benchmark.
- Lista ADR.
- Lista commit M8.
- Checklist M8 DoD.
- Domanda esplicita: "Pushare il tag v1.0.0 e attivare la release pubblica?"

---

## Definition of Done — M8

- THREAT_MODEL.md completo e onesto.
- SECURITY.md con policy disclosure (anche se la GPG key è da fornire).
- README pubblico EN + IT.
- CHANGELOG con tutte le milestone documentate.
- Fuzzing del parser file/JSON/QR senza crash su 10000+ iterazioni random.
- Bench eseguito su almeno il device di sviluppo, output salvato in BENCHMARKS.md.
- Build script per tutte le piattaforme target (esecuzione manuale ok anche se CI parziale).
- Almeno una build di release prodotta localmente per la piattaforma dell'utente (Windows).
- GitHub Actions release workflow scritto (esecuzione attesa al primo tag push).
- Tutti gli ADR (0001..N) in stato `accepted` o `superseded`.
- Tutti i test verdi.
- Audit hygiene: 0 TODO, 0 print sensibili, 0 dipendenze di rete.

A fine M8: report finale all'utente. Tag `v1.0.0` creato localmente. **Push del tag e release pubblica solo con OK esplicito.**

forthaven 1.0.0 è pronto.
