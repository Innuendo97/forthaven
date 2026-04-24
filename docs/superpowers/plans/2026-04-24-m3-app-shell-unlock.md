# M3 App Shell + Unlock — Implementation Plan

> **Per chi apre una nuova sessione di Claude Code:** invoca `superpowers:using-superpowers`, poi `superpowers:executing-plans`. Esegui i task nell'ordine, marca le checkbox, una commit per task. Il plan è autosufficiente — leggilo per intero prima di iniziare.

**Goal:** introdurre l'app Flutter (`lib/`), il design system (`forthaven_ui`), i platform channels stub (`forthaven_platform`), il routing con `go_router`, lo state management con Riverpod, l'i18n bilingue (IT default + EN) via ARB, e le tre schermate **S01 Welcome**, **S02 Create Vault Wizard** (4 sub-step), **S03 Unlock**. Auto-lock service globale. `cryptography_flutter` abilitato per FFI Argon2id.

**Prerequisiti:**
- M1 completata e committata (commit hash inizia con `8f13043` o successivi).
- M2 completata: branch `develop` pulito, `dart pub get && dart analyze && dart test` verde su `forthaven_core` e `forthaven_persistence`.
- Flutter SDK installato ≥3.24, `flutter doctor` verde.

**Documenti da rileggere a inizio sessione:**
1. `CLAUDE.md` (project root).
2. `utils/FORTHAVEN_DESIGN.md` §2 (stack), §4.3 (Argon2 calibrazione), §4.5 (biometric — solo per capire dove M3 si ferma), §6 (UX/UI principles), §7 (struttura monorepo), §8 M3.
3. `utils/FORTHAVEN_WIREFRAMES_USECASE.md` — Parte 0 (design system atoms), S01, S02 (a/b/c/d), S03, sezione shortcut, matrice test relativa.
4. `brand/FORTHAVEN_BRAND.md` — palette, tipografia, voce, regole sull'uso del nome `forthaven`.
5. SVG in `brand/`: `mark-sealed.svg`, `lockup-horizontal.svg`, `app-icon.svg` — vanno copiati in `forthaven/assets/brand/`.
6. Memorie utente (`MEMORY.md`): chat IT, codice EN, commit brevi senza Co-Authored-By.

**Architettura:** Flutter app root in `lib/` con `main.dart` che abilita `FlutterCryptography` (FFI per Argon2id) e monta l'app. Routing con `go_router`. Provider tree con `ProviderScope` Riverpod. Design system in `forthaven_ui` (tokens, atoms, molecules) con tema dark only in M3 (light derivato in M4+). Platform channels in `forthaven_platform` (in M3 espone solo `BiometricCapability.isAvailable()` come stub che ritorna `false` su tutti i target — implementazione reale in M5). Diceware italiana bundled come asset. `flutter_secure_storage` aggiunto alle deps ma usato solo in M5.

**Tech Stack aggiuntivo:** flutter ^3.24, flutter_riverpod ^2.5, go_router ^14.2, cryptography_flutter ^2.3, flutter_animate ^4.5, file_selector ^1.0, shared_preferences ^2.3, flutter_secure_storage ^9.2, intl ^0.19, flutter_localizations (SDK).

**Branch policy:** continui su `develop`, commit atomici, conventional commits subject-only senza Co-Authored-By.

---

## Open questions — brainstormare a inizio sessione

1. **Diceware wordlist italiana**: ~7776 parole. Sorgente proposta: lista di [Mirko Liotta](https://github.com/sicherheitskritisch/diceware-it) (CC0) o derivata. Da bundled come `assets/diceware/it.txt`. Confermare licenza e integrità (hash sha256 della lista nel codice). Alternativa: generare random "memorizzabile" con sillabe, ma diceware è quello richiesto da spec §6 e use case fase 4.
2. **Theme**: dark only in M3, deriving light in M4. Confermare.
3. **Routing topology**: `/welcome`, `/create/passphrase`, `/create/calibrate`, `/create/biometric`, `/create/file`, `/unlock`, `/vault` (shell placeholder per M4). Tutto fuori da Vault è su un `_unauthShell`; tutto dentro Vault è in `_authShell`.
4. **`forthaven_platform` stub**: in M3 espone solo l'interfaccia. Nessun MethodChannel reale. Confermare.
5. **`flutter_secure_storage` keystore opts**: in M3 non usato. Dichiarazione preventiva per non aggiungere dep in M5. Confermare.

---

## File Structure

**Workspace root:**
- `pubspec.yaml` (root) — diventa anche package Flutter app (aggiungere `flutter:` section, `assets:`, `dependencies:` Flutter)
- `assets/brand/` — copia SVG da `../brand/`
- `assets/diceware/it.txt`
- `assets/diceware/en.txt`
- `lib/main.dart`, `lib/app.dart`
- `lib/routing/router.dart`
- `lib/providers/` — `vault_service.dart`, `auto_lock_service.dart`, `recent_vaults.dart`, `theme_provider.dart`
- `lib/screens/welcome/welcome_screen.dart`
- `lib/screens/create/` — `create_passphrase_screen.dart`, `create_calibrate_screen.dart`, `create_biometric_screen.dart`, `create_file_screen.dart`, `create_wizard_state.dart`
- `lib/screens/unlock/unlock_screen.dart`
- `lib/screens/vault/vault_placeholder_screen.dart` (placeholder per M4)
- `lib/services/diceware_service.dart`
- `lib/services/argon2_calibrator.dart`
- `lib/l10n/` — `app_en.arb`, `app_it.arb`, generato `lib/l10n/app_localizations.dart`
- `l10n.yaml` (config gen-l10n)

**Nuovi packages:**
- `packages/forthaven_ui/` — pubspec, analysis_options, README, `lib/forthaven_ui.dart`, `lib/src/tokens/`, `lib/src/atoms/`, `lib/src/molecules/`, `test/`
- `packages/forthaven_platform/` — pubspec, analysis_options, README, `lib/forthaven_platform.dart`, `lib/src/biometric/biometric_capability.dart` (stub), `test/`

**Aggiornamenti:**
- `pubspec.yaml` root → diventa package Flutter app (rinomina `forthaven_workspace` → `forthaven`), aggiunge `forthaven_ui`, `forthaven_platform` al `workspace:`, aggiunge dipendenze Flutter.
- `analysis_options.yaml` root — aggiungere `flutter_lints`?
- `.github/workflows/ci.yml` — aggiungere job Flutter (`flutter test`, `flutter analyze`).

---

## Task 1: Convertire workspace root in app Flutter + aggiungere ui/platform packages

**Files:**
- Modify: `pubspec.yaml` (root)
- Create: `packages/forthaven_ui/pubspec.yaml` + analysis_options + barrel
- Create: `packages/forthaven_platform/pubspec.yaml` + analysis_options + barrel
- Create: `l10n.yaml`
- Create: `lib/l10n/app_en.arb`
- Create: `lib/l10n/app_it.arb`
- Create: `assets/.gitkeep` (placeholder)

- [ ] **Step 1: Aggiornare pubspec.yaml root**

```yaml
name: forthaven
description: >-
  forthaven — vault personale cifrato local-first cross-platform.
publish_to: 'none'
version: 0.3.0  # bumped for M3

environment:
  sdk: ^3.5.0
  flutter: '>=3.24.0'

workspace:
  - packages/forthaven_core
  - packages/forthaven_persistence
  - packages/forthaven_ui
  - packages/forthaven_platform

dependencies:
  flutter:
    sdk: flutter
  flutter_localizations:
    sdk: flutter
  forthaven_core: any
  forthaven_persistence: any
  forthaven_ui: any
  forthaven_platform: any
  cryptography: ^2.7.0
  cryptography_flutter: ^2.3.0
  flutter_riverpod: ^2.5.0
  go_router: ^14.2.0
  flutter_animate: ^4.5.0
  file_selector: ^1.0.0
  shared_preferences: ^2.3.0
  flutter_secure_storage: ^9.2.0
  intl: ^0.19.0

dev_dependencies:
  flutter_test:
    sdk: flutter
  integration_test:
    sdk: flutter
  very_good_analysis: ^6.0.0

flutter:
  generate: true
  uses-material-design: true
  assets:
    - assets/brand/
    - assets/diceware/
  fonts:
    - family: Inter
      fonts:
        - asset: assets/fonts/Inter-Regular.ttf
        - asset: assets/fonts/Inter-Medium.ttf
          weight: 500
        - asset: assets/fonts/Inter-SemiBold.ttf
          weight: 600
        - asset: assets/fonts/Inter-Bold.ttf
          weight: 700
    - family: JetBrainsMono
      fonts:
        - asset: assets/fonts/JetBrainsMono-Regular.ttf
        - asset: assets/fonts/JetBrainsMono-Medium.ttf
          weight: 500
```

> Nota: scarica i font Inter e JetBrains Mono (entrambi OFL/Apache) e copiali in `assets/fonts/`. Se il task corrente di Claude Code non può scaricarli, segnalalo all'utente e procedi senza fonts (fallback Material default).

- [ ] **Step 2: Creare packages forthaven_ui e forthaven_platform**

`packages/forthaven_ui/pubspec.yaml`:

```yaml
name: forthaven_ui
description: Design system riusabile per forthaven (atoms/molecules/organisms).
publish_to: 'none'
version: 0.1.0

environment:
  sdk: ^3.5.0
  flutter: '>=3.24.0'

resolution: workspace

dependencies:
  flutter:
    sdk: flutter
  flutter_animate: ^4.5.0

dev_dependencies:
  flutter_test:
    sdk: flutter
  very_good_analysis: ^6.0.0
```

`packages/forthaven_platform/pubspec.yaml`:

```yaml
name: forthaven_platform
description: Platform channels per forthaven (biometric, secure paste, ecc.).
publish_to: 'none'
version: 0.1.0

environment:
  sdk: ^3.5.0
  flutter: '>=3.24.0'

resolution: workspace

dependencies:
  flutter:
    sdk: flutter

dev_dependencies:
  flutter_test:
    sdk: flutter
  very_good_analysis: ^6.0.0
```

Crea i rispettivi `analysis_options.yaml` (include `../../analysis_options.yaml`), barrel `lib/forthaven_ui.dart` e `lib/forthaven_platform.dart` vuoti, e cartelle `lib/src/` e `test/`.

- [ ] **Step 3: Setup l10n**

`l10n.yaml`:

```yaml
arb-dir: lib/l10n
template-arb-file: app_en.arb
output-localization-file: app_localizations.dart
output-class: AppLocalizations
nullable-getter: false
```

`lib/l10n/app_en.arb`:

```json
{
  "@@locale": "en",
  "appName": "forthaven",
  "welcomeTitle": "Your encrypted vault.",
  "welcomeOpenVault": "Open vault",
  "welcomeCreateVault": "Create new vault",
  "welcomeRecentEmpty": "No recent vaults yet.",
  "createPassphraseTitle": "Choose a passphrase",
  "createPassphrasePlaceholder": "Type or generate",
  "createPassphraseConfirm": "Confirm",
  "createPassphraseSuggest": "Suggest a passphrase",
  "createPassphraseEntropyWeak": "Weak",
  "createPassphraseEntropyOk": "Acceptable",
  "createPassphraseEntropyGood": "Good",
  "createPassphraseEntropyExcellent": "Excellent",
  "createCalibrateTitle": "Tuning your device…",
  "createCalibrateExplanation": "We measure how long your machine takes to derive a key.",
  "createBiometricTitle": "Quick unlock with biometrics",
  "createBiometricEnable": "Enable biometric unlock",
  "createBiometricSkip": "Skip for now",
  "createFileTitle": "Pick where to save your vault",
  "createFileNameLabel": "Vault name",
  "createFileLocationLabel": "Location",
  "createFileBackupAuto": "Keep one automatic backup (.haven.bak)",
  "createFileCreate": "Create vault",
  "unlockTitle": "Unlock vault",
  "unlockButton": "Unlock",
  "unlockBiometric": "Use biometric",
  "unlockOpenDifferent": "Open a different vault",
  "unlockWrongPassphrase": "Wrong passphrase or file altered.",
  "wizardBack": "Back",
  "wizardNext": "Next"
}
```

`lib/l10n/app_it.arb`: stesso schema con valori italiani.

- [ ] **Step 4: Risolvere e verificare**

Run: `flutter pub get && flutter gen-l10n && flutter analyze`
Expected: classe `AppLocalizations` generata in `lib/l10n/app_localizations.dart`. Analyzer pulito.

- [ ] **Step 5: Commit**

```bash
git add pubspec.yaml l10n.yaml lib/l10n/ packages/forthaven_ui/ packages/forthaven_platform/ assets/
git commit -m "chore(workspace): convert root to Flutter app + add ui/platform packages + i18n"
```

---

## Task 2: Design system tokens + dark theme

**Files:**
- Create: `packages/forthaven_ui/lib/src/tokens/colors.dart`
- Create: `packages/forthaven_ui/lib/src/tokens/spacing.dart`
- Create: `packages/forthaven_ui/lib/src/tokens/typography.dart`
- Create: `packages/forthaven_ui/lib/src/tokens/radius.dart`
- Create: `packages/forthaven_ui/lib/src/tokens/motion.dart`
- Create: `packages/forthaven_ui/lib/src/theme.dart`
- Modify: `packages/forthaven_ui/lib/forthaven_ui.dart`

- [ ] **Step 1: Tokens**

`colors.dart` (palette esatta da brand brief + design §6.3):

```dart
import 'package:flutter/material.dart';

abstract final class FtColors {
  static const bg0 = Color(0xFF0E0F13);
  static const bg1 = Color(0xFF15171D);
  static const bg2 = Color(0xFF1D2029);
  static const border = Color(0xFF262A35);
  static const text0 = Color(0xFFE8EAF0);
  static const text1 = Color(0xFFA8ADBD);
  static const text2 = Color(0xFF6D7385);
  static const accent = Color(0xFF8AB4FF);
  static const danger = Color(0xFFFF6B6B);
  static const success = Color(0xFF6BCB7A);
  static const warn = Color(0xFFE4B16A);
}
```

`spacing.dart`, `radius.dart`, `motion.dart`, `typography.dart` — usa i token specificati nella Parte 0 dei wireframes (xs=4..4xl=64; r-sm=6..r-full=9999; Fast=150ms..Lazy=400ms cubic-bezier; 6 stili tipografici).

- [ ] **Step 2: ThemeData dark**

`theme.dart` espone `ThemeData ftDarkTheme` che applica i token a Material 3 ColorScheme + TextTheme.

- [ ] **Step 3: Export e commit**

Append al barrel: `export 'src/tokens/...'; export 'src/theme.dart';`

```bash
git add packages/forthaven_ui/
git commit -m "feat(ui): add design tokens and dark theme"
```

---

## Task 3: Atoms — S.Button, S.TextField, S.SecretField, S.Card, S.TagChip, S.Toast

**Files:**
- Create: `packages/forthaven_ui/lib/src/atoms/s_button.dart`
- Create: `packages/forthaven_ui/lib/src/atoms/s_text_field.dart`
- Create: `packages/forthaven_ui/lib/src/atoms/s_secret_field.dart`
- Create: `packages/forthaven_ui/lib/src/atoms/s_card.dart`
- Create: `packages/forthaven_ui/lib/src/atoms/s_tag_chip.dart`
- Create: `packages/forthaven_ui/lib/src/atoms/s_toast.dart`
- Test: `packages/forthaven_ui/test/atoms/`

Per ogni atom: API minima e API surface coerente con la Parte 0 dei wireframes:

- `SButton({required label, required onPressed, kind: SButtonKind.primary|.secondary|.ghost|.danger, height: 36|44|52})`
- `SSecretField({controller, label, helper, error})` — built-in obscure toggle (👁) e copy (📋); l'icona copy va invocata solo via callback fornito dal genitore (per attivare clipboard service e countdown).
- `SCard({child, padding, onTap?})` — bg-1, radius r-lg, border 1px.
- `STagChip({label, color, onTap?, selected: false})`
- `SToast.show(context, message, {countdownSeconds?})` — bottom-center, con countdown bar se `countdownSeconds != null`.

Widget test per ognuno: render base, interazioni base. Usa `tester.pumpWidget(MaterialApp(theme: ftDarkTheme, home: ...))`.

- [ ] **Step 1–6**: implementare atom per atom, con widget test. Commit unico a fine task.

```bash
git add packages/forthaven_ui/lib/src/atoms/ packages/forthaven_ui/test/atoms/
git commit -m "feat(ui): add atoms — Button, TextField, SecretField, Card, TagChip, Toast"
```

---

## Task 4: Molecules — entropy meter, command palette, wizard progress bar

**Files:**
- Create: `packages/forthaven_ui/lib/src/molecules/entropy_meter.dart`
- Create: `packages/forthaven_ui/lib/src/molecules/wizard_progress.dart`
- Create: `packages/forthaven_ui/lib/src/molecules/command_palette.dart` (skeleton — usato in M4)
- Test: corrispondenti

`EntropyMeter({required entropyBits})`:
- bar di progressione 0–128 bit
- label testuale: <40 = Debole/Weak, 40–60 = Accettabile/Acceptable, 60–80 = Buona/Good, 80–100 = Ottima/Strong, ≥100 = Eccellente/Excellent
- colore bar: danger/warn/text1/success/success
- debounce: la chiamante deve passare entropy debounced; il widget non gestisce timer interno

`WizardProgress({required step, required totalSteps})` — semplice barra orizzontale + label "step X di Y".

`CommandPalette` (skeleton): widget overlay registrabile via `showDialog`, ricerca fuzzy. Stub per M4.

- [ ] **Step 1**: implementazione + widget test.

- [ ] **Step 2: Commit**

```bash
git add packages/forthaven_ui/lib/src/molecules/ packages/forthaven_ui/test/molecules/
git commit -m "feat(ui): add molecules — EntropyMeter, WizardProgress, CommandPalette"
```

---

## Task 5: `forthaven_platform` BiometricCapability stub

**Files:**
- Create: `packages/forthaven_platform/lib/src/biometric/biometric_capability.dart`
- Create: `packages/forthaven_platform/lib/src/secure_window/flag_secure.dart`
- Modify: `packages/forthaven_platform/lib/forthaven_platform.dart`
- Test: `packages/forthaven_platform/test/`

`BiometricCapability`:

```dart
abstract final class BiometricCapability {
  /// Returns whether biometric quick-unlock is available on this
  /// platform/device. M3: stub returning false. M5: real impl via
  /// MethodChannel + local_auth.
  static Future<bool> isAvailable() async => false;
}
```

`FlagSecure`:

```dart
import 'package:flutter/services.dart';

abstract final class FlagSecure {
  static const _channel = MethodChannel('forthaven/flag_secure');

  /// Sets FLAG_SECURE on Android (no-op on other platforms).
  /// M3: stub no-op. Real Android plugin glue in M5.
  static Future<void> enable() async {}
  static Future<void> disable() async {}
}
```

Test: ognuno verifica il comportamento stub.

- [ ] **Step 1: Commit**

```bash
git add packages/forthaven_platform/
git commit -m "feat(platform): add BiometricCapability and FlagSecure stubs"
```

---

## Task 6: Diceware service (Italian + English wordlists)

**Files:**
- Create: `assets/diceware/it.txt` (7776 parole, una per riga)
- Create: `assets/diceware/en.txt` (EFF wordlist, 7776 parole)
- Create: `lib/services/diceware_service.dart`
- Create: `test/services/diceware_service_test.dart`

- [ ] **Step 1: Wordlist IT**

Sorgente: derivata dalla EFF wordlist tradotta italiana (CC0). Alternativa accettabile: lista AGID di parole italiane comuni filtrata a 4–8 caratteri, con hash sha256 nota committato accanto al file (`assets/diceware/it.txt.sha256`).

> Se non riesci a reperire la lista in sessione, marca questo task come **bloccato** e segnala all'utente; non bloccare il resto di M3 (stub `DicewareService.suggestPhrase` che ritorna lista vuota e i test marcati `skip`).

- [ ] **Step 2: Service**

```dart
import 'dart:math';
import 'package:flutter/services.dart' show rootBundle;

class DicewareService {
  DicewareService({required this.locale, Random? random})
      : _random = random ?? Random.secure();

  final String locale; // 'it' or 'en'
  final Random _random;
  List<String>? _words;

  Future<void> _ensureLoaded() async {
    if (_words != null) return;
    final raw = await rootBundle.loadString('assets/diceware/$locale.txt');
    _words = raw.split('\n').where((l) => l.isNotEmpty).toList(growable: false);
    if (_words!.length < 7776) {
      throw StateError('diceware wordlist too short: ${_words!.length}');
    }
  }

  Future<String> suggestPhrase({int wordCount = 6, String separator = '-'}) async {
    await _ensureLoaded();
    final w = _words!;
    return List<String>.generate(
      wordCount,
      (_) => w[_random.nextInt(w.length)],
    ).join(separator);
  }

  /// Estimated entropy in bits for a passphrase generated by [suggestPhrase].
  int entropyBitsFor(int wordCount) =>
      (wordCount * (log(7776) / log(2))).floor();
}
```

- [ ] **Step 3: Test (mock rootBundle)**

Usa `TestWidgetsFlutterBinding.ensureInitialized()` e `rootBundle` con asset di test, oppure refactor `DicewareService` per accettare un `loader` callback.

- [ ] **Step 4: Commit**

```bash
git add assets/diceware/ lib/services/diceware_service.dart test/services/
git commit -m "feat(services): add Diceware service with IT and EN wordlists"
```

---

## Task 7: Argon2 calibrator service

**Files:**
- Create: `lib/services/argon2_calibrator.dart`
- Create: `test/services/argon2_calibrator_test.dart`

```dart
import 'dart:math';
import 'dart:typed_data';
import 'package:forthaven_core/forthaven_core.dart';

class Argon2CalibrationResult {
  Argon2CalibrationResult({required this.params, required this.medianMs});
  final Argon2idParams params;
  final int medianMs;
}

class Argon2Calibrator {
  Argon2Calibrator({Random? random}) : _random = random ?? Random.secure();
  final Random _random;

  /// Find the smallest production-grade params whose derivation time is
  /// in [targetMinMs, targetMaxMs]. Starts from production preset and
  /// reduces memory if too slow.
  Future<Argon2CalibrationResult> calibrate({
    int targetMinMs = 800,
    int targetMaxMs = 1500,
  }) async {
    final candidates = [
      Argon2idParams.production(),
      const Argon2idParams(memoryKiB: 49152, iterations: 3, parallelism: 4),
      const Argon2idParams(memoryKiB: 32768, iterations: 3, parallelism: 4),
      Argon2idParams.mobileLowEnd(),
    ];
    Argon2CalibrationResult? best;
    for (final c in candidates) {
      final ms = await _measure(c);
      if (ms <= targetMaxMs && ms >= targetMinMs) {
        return Argon2CalibrationResult(params: c, medianMs: ms);
      }
      if (best == null || (ms < targetMaxMs && ms > best.medianMs)) {
        best = Argon2CalibrationResult(params: c, medianMs: ms);
      }
    }
    return best!;
  }

  Future<int> _measure(Argon2idParams params) async {
    final argon = Argon2id();
    final pwd = SecureBytes.fromList(List<int>.filled(16, 0x42));
    final salt = Uint8List(32);
    for (var i = 0; i < 32; i++) {
      salt[i] = _random.nextInt(256);
    }
    final samples = <int>[];
    for (var i = 0; i < 3; i++) {
      final sw = Stopwatch()..start();
      final k = await argon.deriveKey(
        password: SecureBytes.fromList(pwd.bytes), salt: salt, params: params,
      );
      sw.stop();
      k.dispose();
      samples.add(sw.elapsedMilliseconds);
    }
    pwd.dispose();
    samples.sort();
    return samples[1];
  }
}
```

- [ ] Test: ritorna sempre uno dei candidati noti, mediana > 0.

- [ ] Commit:

```bash
git add lib/services/argon2_calibrator.dart test/services/
git commit -m "feat(services): add Argon2 calibrator with target time band"
```

---

## Task 8: Riverpod providers — vault, recent vaults, theme, auto-lock

**Files:**
- Create: `lib/providers/vault_state.dart`
- Create: `lib/providers/recent_vaults_provider.dart`
- Create: `lib/providers/theme_provider.dart`
- Create: `lib/providers/auto_lock_provider.dart`
- Create: `test/providers/`

`VaultState`:

```dart
sealed class VaultState {
  const VaultState();
}
class VaultLocked extends VaultState { const VaultLocked(); }
class VaultUnlocking extends VaultState { const VaultUnlocking(); }
class VaultUnlocked extends VaultState {
  const VaultUnlocked(this.vault, this.path);
  final Vault vault;
  final String path;
}
class VaultUnlockFailed extends VaultState {
  const VaultUnlockFailed(this.error);
  final Object error;
}
```

`vaultProvider`: `StateNotifierProvider<VaultNotifier, VaultState>`. Notifier espone `unlock(path, passphrase)`, `lock()`, `setVault(vault)`. La passphrase entra come `SecureBytes`, viene `dispose()` immediatamente dopo derivazione.

`recentVaultsProvider`: lista di path letta/scritta da `shared_preferences`. Capacità max 5. No metadata.

`themeProvider`: dark only in M3 (override per M4+).

`autoLockProvider`: `Stream<int>` countdown, listener globale su `AppLifecycleState` che azzera/blocca.

- [ ] Test: per ogni notifier verifica transizioni di stato.

- [ ] Commit:

```bash
git add lib/providers/ test/providers/
git commit -m "feat(providers): add vault, recent vaults, theme, auto-lock providers"
```

---

## Task 9: Routing con go_router

**Files:**
- Create: `lib/routing/router.dart`
- Create: `lib/routing/routes.dart`

```dart
abstract final class Routes {
  static const welcome = '/';
  static const createPassphrase = '/create/passphrase';
  static const createCalibrate = '/create/calibrate';
  static const createBiometric = '/create/biometric';
  static const createFile = '/create/file';
  static const unlock = '/unlock';
  static const vault = '/vault';
}
```

`router.dart`: `GoRouter` con `redirect` che porta a `/unlock` o `/welcome` in base a `vaultProvider.state`. Implementare `createWizardState` come `Riverpod` provider scopato sotto `_createShell`.

- [ ] Test: navigazione tra schermate da unauth shell.

- [ ] Commit:

```bash
git add lib/routing/
git commit -m "feat(routing): add go_router with auth/unauth shells"
```

---

## Task 10: `main.dart` + `app.dart` con FlutterCryptography enable + ProviderScope

**Files:**
- Create: `lib/main.dart`
- Create: `lib/app.dart`

```dart
// main.dart
import 'package:cryptography_flutter/cryptography_flutter.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterCryptography.enable();
  runApp(const ProviderScope(child: ForthavenApp()));
}
```

```dart
// app.dart
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forthaven_ui/forthaven_ui.dart';

import 'l10n/app_localizations.dart';
import 'routing/router.dart';

class ForthavenApp extends ConsumerWidget {
  const ForthavenApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      onGenerateTitle: (ctx) => AppLocalizations.of(ctx).appName,
      theme: ftDarkTheme,
      darkTheme: ftDarkTheme,
      themeMode: ThemeMode.dark,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
    );
  }
}
```

- [ ] Verifica: `flutter run -d windows` (o `-d macos`/`-d linux` su altri OS) avvia l'app, mostra Welcome (S01) vuota. Su Android: `flutter run -d <device>` e verifica FLAG_SECURE no-op.

- [ ] Commit:

```bash
git add lib/main.dart lib/app.dart
git commit -m "feat(app): bootstrap entrypoint with FlutterCryptography and Material router"
```

---

## Task 11: Schermata S01 Welcome

**Files:**
- Create: `lib/screens/welcome/welcome_screen.dart`
- Create: `test/screens/welcome_screen_test.dart`

UI come da wireframe S01:
- Logo `mark-sealed.svg` 64px + wordmark `forthaven` (lowercase, JetBrainsMono o weight semibold)
- Tagline tradotta (`AppLocalizations.of(ctx).welcomeTitle`)
- 2 CTA full-width: `[Apri vault]` (file_selector picker → naviga a `/unlock`), `[Crea nuovo vault]` (naviga a `/create/passphrase`)
- Lista "Vault recenti" max 5 (vuota se `recentVaultsProvider.state.isEmpty` → mostra `welcomeRecentEmpty`)
- Drag & drop supporto: `DropTarget` (package `desktop_drop` se necessario, altrimenti rinviare a M4)
- Footer tagline secondaria

Widget test:
- render con lista vuota mostra empty state
- render con 2 path mostra 2 ListTile
- tap "Crea nuovo" → router fa push su `/create/passphrase`
- tap "Apri vault" → invoca file_selector mock e poi push su `/unlock`

- [ ] Commit:

```bash
git add lib/screens/welcome/ test/screens/welcome_screen_test.dart
git commit -m "feat(screen): add S01 Welcome screen"
```

---

## Task 12: Wizard Create Vault — S02.a Passphrase

**Files:**
- Create: `lib/screens/create/create_wizard_state.dart`
- Create: `lib/screens/create/create_passphrase_screen.dart`
- Test: `test/screens/create_passphrase_screen_test.dart`

`CreateWizardState` (Riverpod state): `passphrase: SecureBytes?`, `argon2Params: Argon2idParams?`, `biometricEnabled: bool`, `vaultPath: String?`. Vive sotto un `ProviderScope` scopato al wizard, disposto a uscita.

UI S02.a:
- WizardProgress(step=1, totalSteps=4)
- 2 SSecretField (passphrase + conferma)
- EntropyMeter live (debounced 200ms)
- CTA "Genera suggerimento" (chiama `DicewareService.suggestPhrase(wordCount: 6, separator: '-')`, locale dal `Localizations.localeOf`)
- CTA "Avanti" disabilitato se: campo vuoto, mismatch confirmation, entropia < 40 bit (warning, ma overridable con conferma esplicita se < 60 bit)
- "← Indietro" disabilitato (è step 1)

Widget test:
- entropy meter aggiorna su change
- mismatch mostra error
- "Avanti" emette `pushNamed('/create/calibrate')` con state aggiornato

- [ ] Commit:

```bash
git add lib/screens/create/create_wizard_state.dart \
        lib/screens/create/create_passphrase_screen.dart \
        test/screens/create_passphrase_screen_test.dart
git commit -m "feat(screen): add S02.a passphrase wizard step"
```

---

## Task 13: Wizard Create Vault — S02.b Calibrazione + S02.c Biometric + S02.d File

**Files:**
- Create: `lib/screens/create/create_calibrate_screen.dart`
- Create: `lib/screens/create/create_biometric_screen.dart`
- Create: `lib/screens/create/create_file_screen.dart`
- Test: corrispondenti

S02.b: spinner durante `Argon2Calibrator.calibrate()`, mostra parametri risultanti, sezione "Opzioni avanzate" collapsible (override manuale parametri).

S02.c: chiama `BiometricCapability.isAvailable()` (in M3 ritorna sempre `false`); se false mostra "Non disponibile su questo device" e CTA "Salta"; se true mostra "Attiva sblocco biometrico" + "Salta per ora".

S02.d:
- TextField nome file (default "vault")
- Path picker via `file_selector` `getDirectoryPath`
- Checkbox "Backup automatico" (default true)
- CTA "Crea vault" → orchestra:
  1. Crea Vault vuoto: `Vault.emptyAt(DateTime.now().toUtc(), vaultId: ulid())`
  2. `bytes = VaultWriter().encode(vault, passphrase, params)` (pwd dal wizard state)
  3. `VaultFile(path).write(bytes)` (ramo persistence)
  4. Aggiorna `recentVaultsProvider` con il nuovo path
  5. Setta `vaultProvider` a `VaultUnlocked(vault, path)` e dispose passphrase
  6. Naviga a `/vault` (placeholder M3)

Widget test per ogni schermata.

- [ ] Commit:

```bash
git add lib/screens/create/create_calibrate_screen.dart \
        lib/screens/create/create_biometric_screen.dart \
        lib/screens/create/create_file_screen.dart \
        test/screens/
git commit -m "feat(screen): add S02.b calibrate, S02.c biometric, S02.d file wizard steps"
```

---

## Task 14: Schermata S03 Unlock

**Files:**
- Create: `lib/screens/unlock/unlock_screen.dart`
- Create: `test/screens/unlock_screen_test.dart`

UI S03:
- Logo + nome vault (basename del file path passato come query param `?path=...`)
- SSecretField passphrase
- CTA "Sblocca" → `vaultProvider.notifier.unlock(path, passphrase)`
  - mostra spinner durante derivazione
  - on success → naviga a `/vault`
  - on `WrongPassphraseException` → shake + lockout progressivo (1s, 2s, 4s, 8s, capped a 30s)
  - on `InvalidVaultFormatException` → full-screen error "file alterato o corrotto"
- Separatore "oppure"
- CTA "Usa biometric" se `BiometricCapability.isAvailable()` (in M3 sempre false → bottone nascosto)
- Link "Apri un vault diverso" → torna a `/welcome`

Implementazione lockout: `LockoutController` interno alla schermata che traccia `failedAttempts` e calcola il delay con `Future.delayed`.

Widget test:
- input passphrase corretta → unlock + navigate
- input passphrase sbagliata → shake + delay (verificato con `fakeAsync`)
- file corrotto → mostra full-screen error
- 4 tentativi consecutivi sbagliati → delay raddoppia (1s → 2s → 4s → 8s)

- [ ] Commit:

```bash
git add lib/screens/unlock/ test/screens/unlock_screen_test.dart
git commit -m "feat(screen): add S03 Unlock screen with progressive lockout"
```

---

## Task 15: Vault placeholder screen + auto-lock service globale

**Files:**
- Create: `lib/screens/vault/vault_placeholder_screen.dart`
- Modify: `lib/app.dart` (aggiungere `WidgetsBindingObserver` per auto-lock)

VaultPlaceholderScreen: schermata minima "Vault aperto — implementazione lista in M4. Path: <path>. Entries: <count>. [🔒 Lock]". Premendo Lock → `vaultProvider.notifier.lock()` → router redirige a `/welcome`.

Auto-lock: `AutoLockService` ascolta `AppLifecycleState.paused`/`inactive` e timer di inattività (default 300s da `Settings.defaults`). A scadenza → `vaultProvider.notifier.lock()`.

Widget test: simula `inactive`, avanza tempo, verifica lock.

- [ ] Commit:

```bash
git add lib/screens/vault/ lib/app.dart
git commit -m "feat(app): add vault placeholder + global auto-lock observer"
```

---

## Task 16: CI Flutter

**Files:**
- Modify: `.github/workflows/ci.yml`

Aggiungere job `flutter-check` su Ubuntu:
- `subosito/flutter-action@v2` channel stable
- `flutter pub get`
- `flutter gen-l10n`
- `flutter analyze`
- `flutter test`
- (opzionale) `flutter test integration_test/` se M3 ne ha

Il job preesistente `check` (Dart-only) resta, ma escludere il package `forthaven` (Flutter app) dai test Dart-only — testato dal job Flutter.

- [ ] Commit:

```bash
git add .github/workflows/ci.yml
git commit -m "chore(ci): add Flutter analyze and test job"
```

---

## Task 17: README aggiornati + screenshot manuali

**Files:**
- Modify: `README.md` (root)
- Modify: `packages/forthaven_ui/README.md`
- Modify: `packages/forthaven_platform/README.md`

Sezioni nuove:
- "Run dev": `flutter run -d windows|macos|linux|android|ios`
- "Workspace packages" — aggiunti ui e platform
- "Schermate disponibili in M3": Welcome, Create Vault Wizard, Unlock

> Non aggiungere screenshot dell'app finché non sono presi a mano: il task chiude con "TODO screenshot dopo run manuale".

- [ ] Commit:

```bash
git add README.md packages/forthaven_ui/README.md packages/forthaven_platform/README.md
git commit -m "docs(m3): update READMEs with new packages and run instructions"
```

---

## Task 18: Verifica finale + report

- [ ] **Step 1**: `flutter pub get && flutter gen-l10n && flutter analyze && flutter test` — tutto verde.
- [ ] **Step 2**: `dart pub get && dart analyze --fatal-infos` su tutto il workspace.
- [ ] **Step 3**: `cd packages/forthaven_core && dart test` — verde.
- [ ] **Step 4**: `cd packages/forthaven_persistence && dart test` — verde.
- [ ] **Step 5**: `flutter run -d windows` (o piattaforma equivalente). Verifica manuale flusso end-to-end: Welcome → Create wizard 4 step → Vault placeholder → Lock → Unlock → Vault placeholder.
- [ ] **Step 6**: report al user con: schermate funzionanti, lista commit, eventuali ADR.

**Non iniziare M4 senza OK esplicito.**

---

## Definition of Done — M3

- App Flutter eseguibile su almeno una piattaforma desktop (preferibilmente Windows visto che l'utente ne usa una).
- Welcome (S01), Create Wizard 4-step (S02.a–d), Unlock (S03) funzionanti end-to-end.
- Vault placeholder con Lock funzionante.
- Auto-lock service attivo.
- i18n funzionante: l'app si avvia in italiano se locale `it_IT`, altrimenti EN.
- Design system con almeno 6 atom + 3 molecule, theme dark applicato globalmente.
- `forthaven_platform` con stub per BiometricCapability + FlagSecure.
- `flutter analyze`, `flutter test`, `dart test` su tutti i package: verdi.
- `cryptography_flutter` abilitato in `main.dart` (Argon2id ora è ~50–100x più veloce in app).
- README aggiornati.
- Nessun `TODO` in code (tracciato via grep). Nessun `print/debugPrint` con segreti.
- Eventuali ADR creati durante M3 in stato `accepted`.

A fine M3: report al user con coverage, commit, ADR. **Non iniziare M4 senza OK esplicito.**
