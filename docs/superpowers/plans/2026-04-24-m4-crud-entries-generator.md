# M4 CRUD Entries + Vault Home + Generator + TOTP — Implementation Plan

> **Per chi apre una nuova sessione di Claude Code:** invoca `superpowers:using-superpowers`, poi `superpowers:executing-plans`. Esegui i task nell'ordine, marca le checkbox, una commit per task.

**Goal:** vault funzionalmente utilizzabile end-to-end. Lista entries con ricerca fuzzy, form CRUD per tutti gli 8 `EntryKind`, password generator (diceware + random) con entropy live, TOTP countdown ring, clipboard auto-clear, settings minimi (auto-lock, clipboard timeout). Schermate **S04 Desktop**, **S05 Mobile**, **S06 Entry Detail**, **S07 Type picker**, **S08 Form + Generator**.

**Prerequisiti:**
- M3 completata: app Flutter eseguibile, S01/S02/S03 funzionanti, vault placeholder + lock + auto-lock attivi.
- `git status` su `develop` pulito.
- `flutter analyze`, `flutter test`, `dart test` verdi.

**Documenti da rileggere:**
1. `CLAUDE.md`.
2. `utils/FORTHAVEN_DESIGN.md` §3 (modello dati), §4.6 (memoria sensibile + clipboard auto-clear), §6 (UX/UI).
3. `utils/FORTHAVEN_WIREFRAMES_USECASE.md` — S04 (desktop three-pane), S05 (mobile), S06 (entry detail), S07 (type picker), S08 (form + generator); shortcut Ctrl+K/Ctrl+N/Ctrl+L; matrice test S04–S08.
4. `brand/FORTHAVEN_BRAND.md` — voce e regole stringhe.
5. Memorie utente (`MEMORY.md`).

**Architettura:** `VaultNotifier` (già introdotto in M3) estende API: `addEntry`, `updateEntry`, `deleteEntry` (crea tombstone), `addTag`, `addRelation`. Ogni mutation: aggiorna `Vault`, scrive su disco via `VaultFile.write(VaultWriter().encode(...))`. La passphrase è mantenuta in memoria come `SecureBytes` finché il vault è unlocked (necessario per re-encrypt a ogni write); è disposta a `lock()`. Clipboard service con timer auto-clear e tracciamento "ultimo copiato da forthaven" via hash. Layout responsive: `MediaQuery` con breakpoint a 700/1100 per mobile/tablet/desktop.

**Tech Stack aggiuntivo:** `package:otp ^3.1.4` per TOTP RFC 6238, `package:url_launcher ^6.3.0` per aprire URL associate alle entry (opzionale, rimuovibile se considerato superficie di attacco).

---

## Open questions — brainstormare a inizio sessione

1. **Save policy**: ogni edit (anche di un singolo campo) triggera write atomic + re-encrypt completo? Costo: ~1 sec di CPU per write (Argon2 + zstd + AEAD). Alternativa: debounce 1.5s su edit consecutivi; write su blur del field o save esplicito. **Proposta: debounce 1.5s + save esplicito su Esc/Cmd+S.** Confermare.
2. **`url_launcher`**: aggiunge dipendenza che apre URL via OS handler. Vincolo di design §0 dice "nessuna rete" — `url_launcher` non apre rete dall'app, ma delega all'OS. **Proposta: includere ma con conferma utente** (dialog "Aprire <url> nel browser?") + flag in settings per disabilitare. Confermare.
3. **Search fuzzy**: implementazione manuale (token-based + Levenshtein semplificato) vs `package:fuzzy` o `package:fuzzywuzzy`. **Proposta: manuale**, ricerca su `title + username + url + tagNames` (mai segreti); MAI sui campi password/totp_secret/note_content. Confermare.
4. **Password generator entropy**: per random charset usa formula `bits = length * log2(charsetSize)`; per diceware `bits = words * log2(7776) ≈ words * 12.92`. Confermare la matematica usata in UI.
5. **TOTP secret import**: M4 supporta solo input manuale base32. Import da otpauth:// URI o QR rinviato a M4.5 o M5. Confermare.

---

## File Structure

**Nuovi/modificati:**
- `lib/screens/vault/vault_home_screen.dart` (sostituisce placeholder M3)
- `lib/screens/vault/desktop/vault_home_desktop.dart` (S04)
- `lib/screens/vault/mobile/vault_home_mobile.dart` (S05)
- `lib/screens/vault/widgets/entry_list_item.dart`, `tag_filter_sidebar.dart`, `search_bar.dart`
- `lib/screens/entry/entry_detail_screen.dart` (S06)
- `lib/screens/entry/entry_form_screen.dart` (S08, dispatcha per kind)
- `lib/screens/entry/forms/` — `password_form.dart`, `secure_note_form.dart`, `identity_form.dart`, `card_form.dart`, `ssh_key_form.dart`, `totp_form.dart`, `file_blob_form.dart`, `custom_form.dart`
- `lib/screens/entry/new_entry_picker_screen.dart` (S07)
- `lib/screens/entry/widgets/password_generator_sheet.dart`
- `lib/screens/entry/widgets/totp_countdown_ring.dart`
- `lib/services/clipboard_service.dart`
- `lib/services/password_generator.dart`
- `lib/services/totp_service.dart`
- `lib/services/fuzzy_search.dart`
- `lib/providers/entries_filter_provider.dart`
- `lib/screens/settings/settings_screen.dart` (settings minimi: auto-lock, clipboard, theme readonly)
- `packages/forthaven_ui/lib/src/molecules/totp_ring.dart`
- `packages/forthaven_ui/lib/src/organisms/three_pane_layout.dart`

**Aggiornamenti providers M3:**
- `lib/providers/vault_state.dart` — Notifier con addEntry/updateEntry/deleteEntry + write debounce
- `lib/providers/recent_vaults_provider.dart` — touch su unlock
- `lib/providers/auto_lock_provider.dart` — usa `Settings.autoLockSeconds` dal vault corrente

---

## Task 1: Estendere `VaultNotifier` con CRUD + write debounce

**Files:**
- Modify: `lib/providers/vault_state.dart`
- Test: `test/providers/vault_state_test.dart` (estendere)

API nuova:
- `addEntry(Entry e)` → vault.entries + [e], updatedAt = now, scheduleWrite()
- `updateEntry(Entry e)` → sostituisce per id, updatedAt, scheduleWrite()
- `deleteEntry(String id)` → rimuove da entries, aggiunge Tombstone, scheduleWrite()
- `setSettings(Settings s)` → vault.settings = s, scheduleWrite()
- `forceWrite()` (per Cmd+S)
- privato `scheduleWrite()` con `Timer(Duration(milliseconds: 1500))` resettabile

Su `lock()`: `forceWrite()` se dirty + dispose passphrase + dispose dataKey.

Test: addEntry triggera write dopo 1500ms; updateEntry su stessa entry consecutivamente fa write una sola volta dopo 1500ms dall'ultimo cambio.

Commit: `feat(providers): extend VaultNotifier with CRUD ops and debounced write`

---

## Task 2: ClipboardService

**Files:**
- Create: `lib/services/clipboard_service.dart`
- Test: `test/services/clipboard_service_test.dart`

```dart
class ClipboardService {
  ClipboardService({required this.clearAfterSeconds});

  final int clearAfterSeconds;
  Timer? _clearTimer;
  String? _lastCopiedHash;

  Future<void> copySecret(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    _lastCopiedHash = sha256.convert(utf8.encode(value)).toString();
    _clearTimer?.cancel();
    _clearTimer = Timer(Duration(seconds: clearAfterSeconds), _maybeClear);
  }

  Future<void> _maybeClear() async {
    final current = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    if (current != null) {
      final h = sha256.convert(utf8.encode(current)).toString();
      if (h == _lastCopiedHash) {
        await Clipboard.setData(const ClipboardData(text: ''));
      }
    }
    _lastCopiedHash = null;
  }
}
```

Test: copia, verifica clipboard, fakeAsync avanza a clearAfterSeconds, verifica clipboard vuota; se l'utente copia altro fra i due tempi → non clear.

Commit: `feat(services): add ClipboardService with hash-tracked auto-clear`

---

## Task 3: PasswordGenerator (random + diceware)

**Files:**
- Create: `lib/services/password_generator.dart`
- Test: `test/services/password_generator_test.dart`

```dart
class PasswordGenerator {
  PasswordGenerator({required this.diceware, Random? random})
      : _random = random ?? Random.secure();

  final DicewareService diceware;
  final Random _random;

  String randomPassword({
    required int length,
    required bool upper,
    required bool lower,
    required bool digits,
    required bool symbols,
    required bool excludeAmbiguous,
  }) {
    final pools = <String>[];
    if (upper) pools.add(excludeAmbiguous ? _upperSafe : _upperFull);
    if (lower) pools.add(excludeAmbiguous ? _lowerSafe : _lowerFull);
    if (digits) pools.add(excludeAmbiguous ? _digitsSafe : _digitsFull);
    if (symbols) pools.add(_symbols);
    if (pools.isEmpty) {
      throw ArgumentError('at least one charset must be enabled');
    }
    final all = pools.join();
    final out = StringBuffer();
    for (var i = 0; i < length; i++) {
      out.writeCharCode(all.codeUnitAt(_random.nextInt(all.length)));
    }
    return out.toString();
  }

  Future<String> dicewarePhrase({int wordCount = 6, String separator = '-'}) {
    return diceware.suggestPhrase(wordCount: wordCount, separator: separator);
  }

  /// Shannon entropy in bits for a random password.
  double randomEntropyBits({
    required int length,
    required bool upper,
    required bool lower,
    required bool digits,
    required bool symbols,
    required bool excludeAmbiguous,
  }) {
    final size = (upper ? (excludeAmbiguous ? _upperSafe : _upperFull).length : 0) +
        (lower ? (excludeAmbiguous ? _lowerSafe : _lowerFull).length : 0) +
        (digits ? (excludeAmbiguous ? _digitsSafe : _digitsFull).length : 0) +
        (symbols ? _symbols.length : 0);
    if (size == 0) return 0.0;
    return length * (log(size) / log(2));
  }

  double dicewareEntropyBits(int wordCount) =>
      wordCount * (log(7776) / log(2));

  static const _upperFull = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  static const _upperSafe = 'ABCDEFGHJKLMNPQRSTUVWXYZ'; // no I, O
  static const _lowerFull = 'abcdefghijklmnopqrstuvwxyz';
  static const _lowerSafe = 'abcdefghijkmnpqrstuvwxyz';  // no l, o
  static const _digitsFull = '0123456789';
  static const _digitsSafe = '23456789';                 // no 0, 1
  static const _symbols = r"!@#$%&*+-=?_~^.,;:";
}
```

Test: lunghezza output, entropia coerente, pool vuoto throw, charset escludere ambiguous esclude effettivamente.

Commit: `feat(services): add PasswordGenerator (random + diceware) with entropy`

---

## Task 4: TotpService + countdown ring widget

**Files:**
- Add dep: `package:otp ^3.1.4` in `pubspec.yaml` root
- Create: `lib/services/totp_service.dart`
- Create: `packages/forthaven_ui/lib/src/molecules/totp_ring.dart`
- Test: corrispondenti

```dart
class TotpService {
  String currentCode({
    required String secretBase32,
    int digits = 6,
    int period = 30,
    String algorithm = 'SHA1',
  }) {
    return OTP.generateTOTPCodeString(
      secretBase32,
      DateTime.now().millisecondsSinceEpoch,
      length: digits,
      interval: period,
      algorithm: _toAlgorithm(algorithm),
      isGoogle: true,
    );
  }

  Duration timeLeft({int period = 30, DateTime? now}) {
    final t = (now ?? DateTime.now()).millisecondsSinceEpoch ~/ 1000;
    final secondsIntoPeriod = t % period;
    return Duration(seconds: period - secondsIntoPeriod);
  }

  Algorithm _toAlgorithm(String s) => switch (s.toUpperCase()) {
        'SHA1' => Algorithm.SHA1,
        'SHA256' => Algorithm.SHA256,
        'SHA512' => Algorithm.SHA512,
        _ => throw ArgumentError('Unsupported TOTP algorithm: $s'),
      };
}
```

`TotpRing` widget: CustomPainter su `Ticker` che disegna anello circolare con arco proporzionale a `timeLeft / period`. Colore: accent → warn negli ultimi 5s.

Test: codice corretto su timestamp noti (vettori RFC 6238), timeLeft monotono decrescente.

Commit: `feat(services): add TOTP service and countdown ring widget`

---

## Task 5: FuzzySearch service

**Files:**
- Create: `lib/services/fuzzy_search.dart`
- Test: `test/services/fuzzy_search_test.dart`

```dart
class FuzzyMatcher {
  /// Score 0..1, 1 = perfect prefix match, 0 = no match.
  double score(String haystack, String needle) {
    if (needle.isEmpty) return 1.0;
    final h = haystack.toLowerCase();
    final n = needle.toLowerCase();
    if (h.contains(n)) {
      // boost prefix match
      return h.startsWith(n) ? 1.0 : 0.8;
    }
    // subsequence match: each needle char appears in order
    var hi = 0;
    var matched = 0;
    for (final c in n.codeUnits) {
      while (hi < h.length && h.codeUnitAt(hi) != c) {
        hi++;
      }
      if (hi >= h.length) return 0.0;
      matched++;
      hi++;
    }
    return 0.4 + 0.4 * (matched / n.length); // 0.4..0.8
  }
}

extension EntrySearch on Entry {
  /// Build a single haystack string from non-secret fields.
  String get searchHaystack {
    final username = (data['username'] as String?) ?? '';
    final url = (data['url'] as String?) ?? '';
    return '$title $username $url ${tagIds.join(' ')}';
  }
}
```

Test: `score('GitHub', 'gh') > 0`, `score('GitHub', 'xyz') == 0`, prefix match scoring.

Commit: `feat(services): add fuzzy search matcher (non-secret fields only)`

---

## Task 6: ThreePaneLayout organism

**Files:**
- Create: `packages/forthaven_ui/lib/src/organisms/three_pane_layout.dart`
- Test: `packages/forthaven_ui/test/organisms/three_pane_layout_test.dart`

API:
```dart
class ThreePaneLayout extends StatelessWidget {
  const ThreePaneLayout({
    required this.sidebar,    // ~240px
    required this.list,       // central
    required this.detail,     // right
  });
}
```

Use case: vault home desktop. Mobile usa stack/bottom-nav diverso.

Commit: `feat(ui): add ThreePaneLayout organism`

---

## Task 7: Vault Home Desktop (S04)

**Files:**
- Create: `lib/screens/vault/vault_home_screen.dart` (dispatcher mobile/desktop)
- Create: `lib/screens/vault/desktop/vault_home_desktop.dart`
- Create: `lib/screens/vault/widgets/entry_list_item.dart`
- Create: `lib/screens/vault/widgets/tag_filter_sidebar.dart`
- Create: `lib/screens/vault/widgets/search_bar.dart`
- Create: `lib/providers/entries_filter_provider.dart`
- Test: corrispondenti

`vault_home_screen.dart` sostituisce il placeholder M3:

```dart
class VaultHomeScreen extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = MediaQuery.of(context).size.width;
    if (w >= 1100) return const VaultHomeDesktop();
    return const VaultHomeMobile(); // M4 task 8
  }
}
```

`VaultHomeDesktop` usa `ThreePaneLayout`:
- Sidebar: TagFilterSidebar (lista tag dal vault, click toggla filter)
- List: EntryList virtual (`ListView.builder`), usa `entriesFilterProvider` che applica search + tag filter
- Detail: se `selectedEntryId == null` → empty state; altrimenti EntryDetail

Topbar: 52px con logo + nome vault + SearchBar + `[+ Nuova]` + `⚙` settings + `🔒` lock.

Shortcut globali (CallbackShortcuts):
- `Ctrl+K` / `Cmd+K` → focus SearchBar
- `Ctrl+N` / `Cmd+N` → naviga a `/vault/new`
- `Ctrl+L` / `Cmd+L` → lock immediato
- `Esc` → chiudi pane dettaglio

`entriesFilterProvider`: combina `searchQuery` (StateProvider<String>) + `selectedTags` (StateProvider<Set<String>>) e produce `List<Entry>` filtrata + scored, ordinata per score desc.

Test: render con vault vuoto, render con 5 entries + filtro tag, search input filtra, shortcuts intercettati.

Commit: `feat(screen): add S04 desktop vault home (three-pane + shortcuts)`

---

## Task 8: Vault Home Mobile (S05)

**Files:**
- Create: `lib/screens/vault/mobile/vault_home_mobile.dart`
- Test

UI:
- AppBar 56px con drawer menu, titolo, search icon, `+`
- Tab chip orizzontale: Tutte / Pref / Recenti (in M4 implementare solo "Tutte"; Pref/Recenti = filtri scrivibili poi)
- ListView item 72px (`EntryListItem`)
- BottomNav 64px: ⊞ Lista (M4) / ◈ Grafo (placeholder M6) / ⚙ Settings (basic M4) / 🔒 Lock
- Pull-to-refresh: ricarica vault dal file
- Long-press → bottom sheet quick actions (copy username/password)
- Swipe left = preferisci (toggle); swipe right = elimina (con conferma)

Test: layout mobile, swipe interazioni con `WidgetTester.drag`.

Commit: `feat(screen): add S05 mobile vault home (bottom-nav + swipe)`

---

## Task 9: Entry Detail (S06)

**Files:**
- Create: `lib/screens/entry/entry_detail_screen.dart`
- Test

UI per Password kind (gli altri tipi rendono variante):
- Header back + ⋯ menu
- Titolo + chip dei tag
- Sezioni:
  - Username (tap per copy)
  - Password (campo masked, 👁 reveal, 📋 copy con toast countdown via ClipboardService.copySecret)
  - URL (tap apre dialog conferma → url_launcher)
  - TOTP (se presente otp_seed nel data: TotpRing + codice corrente)
  - Note (markdown read-only o textarea)
  - Collegate (relations from this entry → tap naviga)
- Footer: timestamp createdAt/updatedAt
- CTA "Modifica" → `entry_form_screen.dart`

Reveal animation: blur → text via `flutter_animate`.

Edit inline su tap field: trasforma in TextField, on blur → chiama `vaultNotifier.updateEntry()`.

Menu ⋯: Duplica, Sposta tag, Elimina (con conferma), Condividi via QR (placeholder M7).

Test:
- reveal toggle
- copy invoca clipboardService e mostra toast
- edit field on blur invoca update
- delete con conferma chiama deleteEntry

Commit: `feat(screen): add S06 entry detail with reveal/copy/inline-edit`

---

## Task 10: New entry type picker (S07)

**Files:**
- Create: `lib/screens/entry/new_entry_picker_screen.dart`
- Test

UI: griglia 3 colonne (mobile: stack 2 col) con 8 card (icona + label):
- 🔑 Password → `/vault/new/password`
- 📝 Nota → `/vault/new/secure_note`
- 🪪 Identità → `/vault/new/identity`
- 💳 Carta → `/vault/new/card`
- 🔐 SSH → `/vault/new/ssh_key`
- 🔢 TOTP → `/vault/new/totp`
- 📎 File → `/vault/new/file_blob`
- ⋯ Custom → `/vault/new/custom`

Frecce + Enter navigano (focus management).

Commit: `feat(screen): add S07 new entry type picker`

---

## Task 11: Entry form dispatcher + Password form + Generator sheet (S08)

**Files:**
- Create: `lib/screens/entry/entry_form_screen.dart` (dispatcher per kind)
- Create: `lib/screens/entry/forms/password_form.dart`
- Create: `lib/screens/entry/widgets/password_generator_sheet.dart`
- Test

`entry_form_screen.dart`: legge `kind` dalla route, dispatcha al form corrispondente.

`PasswordForm`:
- Sezioni: Titolo*, Username, Password*, URL, Tag, Note
- Password field con icone 👁 / 📋 / ⚡ (apre `PasswordGeneratorSheet`)
- On save: chiama `vaultNotifier.addEntry(Entry(...))` o `.updateEntry(...)`

`PasswordGeneratorSheet`:
- Tab toggle: Random / Diceware
- Random: display password + slider lunghezza (default 20, range 8–64), checkbox Maiuscole/Minuscole/Numeri/Simboli/Escludi ambigui
- Diceware: slider word count (4/5/6), separator selector (- / · / spazio)
- Entropy meter live (debounce 200ms)
- CTA: 🔄 Rigenera, ✓ Usa questa
- Mai mantenere history delle password generate

Commit: `feat(screen): add S08 entry form dispatcher + password form + generator sheet`

---

## Task 12: Form per gli altri 7 EntryKind

**Files:**
- Create: `lib/screens/entry/forms/secure_note_form.dart`
- Create: `lib/screens/entry/forms/identity_form.dart`
- Create: `lib/screens/entry/forms/card_form.dart`
- Create: `lib/screens/entry/forms/ssh_key_form.dart`
- Create: `lib/screens/entry/forms/totp_form.dart`
- Create: `lib/screens/entry/forms/file_blob_form.dart`
- Create: `lib/screens/entry/forms/custom_form.dart`
- Test per ognuno

Schema dati per kind (richiama design §3.2):
- secure_note: title + content (markdown textarea)
- identity: full_name + birthdate + fiscal_code + id_card_number + addresses[] + phones[] + emails[]
- card: holder + number (PCI safe display, masked except last 4) + expiry + cvv + pin + brand
- ssh_key: algorithm + private_key_pem (multiline) + public_key + passphrase + hosts[]
- totp: issuer + account + secret_base32 + digits + period + algorithm
- file_blob: filename + mime + bytes_b64 (file_selector picker, max 1 MB con warning) + sha256 (auto)
- custom: lista di {name, value, secret: bool}

Per file_blob: usa `file_selector` per scegliere il file, calcola sha256 con `package:cryptography` Sha256, encode base64. Se >1MB warning ma permette procedere. Se >5MB blocca.

Commit unico per tutti i form (atomico ma grande):
```bash
git add lib/screens/entry/forms/ test/screens/entry/forms/
git commit -m "feat(screen): add forms for all EntryKind variants"
```

---

## Task 13: Settings screen (basic, M4 scope)

**Files:**
- Create: `lib/screens/settings/settings_screen.dart`
- Test

Sezioni minime per M4:
- SBLOCCO: auto-lock select (60s/300s/900s/mai), clipboard auto-clear (10s/20s/60s/mai)
- INTERFACCIA: tema (read-only "Scuro", verrà reso editabile in M4 task aggiuntivo se necessario)
- INFO: versione app (da `pubspec.yaml`), licenza, link a threat model (placeholder)
- CTA Lock: `🔒 Chiudi e blocca vault`

Le sezioni VAULT (cambia passphrase), TRASFERIMENTO (export/import), AVANZATE (decoy), BIOMETRIC sono **fuori M4** (rispettivamente M5, M5, M6, M5).

Settings persisted via `VaultNotifier.setSettings(s)`.

Commit: `feat(screen): add basic settings (auto-lock, clipboard, info)`

---

## Task 14: Routing update + integration test e2e

**Files:**
- Modify: `lib/routing/router.dart`
- Modify: `lib/routing/routes.dart`
- Create: `integration_test/m4_e2e_test.dart`

Aggiungi route:
- `/vault` → VaultHomeScreen (sostituisce placeholder)
- `/vault/new` → NewEntryPickerScreen
- `/vault/new/:kind` → EntryFormScreen
- `/vault/entry/:id` → EntryDetailScreen
- `/settings` → SettingsScreen

Integration test (use case fasi 11–17 dei wireframes adattate):
1. Apri app, vai a Welcome
2. Crea vault con passphrase nota in tmpdir
3. Aggiungi 1 entry password
4. Lock
5. Unlock con stessa passphrase
6. Verifica che l'entry sia ancora presente

Su CI Flutter, integration test richiede `flutter_driver` o `integration_test` con `IntegrationTestWidgetsFlutterBinding`. Documenta `flutter test integration_test/` come comando.

Commit: `test(integration): add M4 end-to-end create-add-lock-unlock test`

---

## Task 15: Verifica finale + report

- [ ] `flutter analyze` verde su tutti i package.
- [ ] `flutter test` verde.
- [ ] `flutter test integration_test/` verde sul desktop.
- [ ] `dart test` verde su forthaven_core, forthaven_persistence.
- [ ] Esecuzione manuale del use case dei wireframes fasi 11–17 (Marco crea entries, le visualizza, le edita).
- [ ] Verifica clipboard auto-clear funzionante (copia password, attendi N secondi, paste).
- [ ] Verifica TOTP ring countdown.
- [ ] Verifica shortcut Ctrl+K/N/L su desktop.
- [ ] Report al user.

**Non iniziare M5 senza OK esplicito.**

---

## Definition of Done — M4

- Vault home funzionante in modalità desktop e mobile.
- CRUD completo su tutti gli 8 EntryKind.
- Search fuzzy live, filtri per tag.
- Password generator con entropy live, sia random sia diceware.
- TOTP code + ring countdown.
- Clipboard auto-clear con tracking hash.
- Settings con auto-lock + clipboard timeout funzionanti.
- Shortcut Ctrl+K / Ctrl+N / Ctrl+L su desktop.
- Integration test e2e verde.
- Nessun TODO. Nessun print/debugPrint con segreti.
- ADR eventuali in stato accepted.
