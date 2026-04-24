# M6 Constellation View + Decoy Vault — Implementation Plan

> **Per chi apre una nuova sessione di Claude Code:** invoca `superpowers:using-superpowers`, poi `superpowers:executing-plans`.

**Goal:** introdurre la **vista grafo Constellation (S09)** come alternativa alla lista, con simulazione force-directed leggera, creazione/editing visivo di `Relation`, persistenza nel vault. Aggiungere il **Decoy Vault** (S12 sezione AVANZATE) come feature flag opzionale: due passphrase per lo stesso file, ognuna decifra un payload distinto, con plausible deniability dichiarata. Bump del formato file a `FORMAT_VER=4`.

**Prerequisiti:**
- M5 completata (biometric, import/export, change passphrase, settings completo).
- Branch `develop` pulito, build verde.

**Documenti da rileggere:**
1. `CLAUDE.md`.
2. `utils/FORTHAVEN_DESIGN.md` §3.3 (relations), §5.2 (Constellation), §5.4 (Decoy vault), §6.3 (palette per node colors), §11.4 (anti-pattern).
3. `utils/FORTHAVEN_WIREFRAMES_USECASE.md` — S09 (constellation), S12 sezione AVANZATE, use case fasi 17–18.
4. `forthaven/docs/superpowers/specs/2026-04-24-m1-crypto-foundation-design.md` §5 + plan M2/M5 per layout v3 → estendere a v4.
5. ADR 0001, 0002 (se M5 ne ha creati altri, anche quelli).
6. Memorie utente.

**Architettura (Constellation):** `CustomPainter` su `SingleTickerProviderStateMixin` con `Ticker` a 60fps. Modello fisica: `ForceSimulation` interna che applica repulsione Coulomb fra nodi, attrazione spring sugli archi (relations), centratura debole. Stop physics dopo 3s di stabilità (energia totale < soglia). `InteractiveViewer` per pan/zoom desktop; gesture detector con scale + drag per mobile. Tap su nodo → bottom sheet o pane laterale con dettagli + CTA "Apri entry". Long-press su nodo A + drag a nodo B → menu kind (linked/derived/alias) → crea Relation.

**Architettura (Decoy):** estende formato a v4 con due blocchi ciphertext indipendenti. Header v4 = header v3 + 1 byte `DECOY_FLAG` + 8 byte `DECOY_LEN_A` + 8 byte `DECOY_LEN_B`. Se `DECOY_FLAG=0`, solo blocco A presente (uguale a v3 con BIO opzionale). Se `DECOY_FLAG=1`, blocchi A e B coesistono: VaultReader prova a decifrare A; se fallisce, prova B; se fallisce entrambi, `WrongPassphraseException`. **L'header non rivela quale blocco corrisponde a quale passphrase**: trial decryption.

**Tech Stack aggiuntivo:** nessuno. Pure Flutter.

---

## Open questions — brainstormare a inizio sessione

1. **Force simulation params**: Coulomb constant, spring stiffness, damping. **Proposta**: valori di default sintonizzati per 10–500 nodi su monitor desktop (k_repel=8000, k_spring=0.05, damping=0.85, stop threshold energy < 0.5). Confermare e tunare empiricamente.
2. **Bump FORMAT_VER per decoy**: v3 supporta bio block ma un solo payload. v4 introduce decoy. Reader v4 deve sapere leggere v1/v2/v3/v4 (backward compat completa). Confermare.
3. **Decoy + biometric**: sono compatibili? La biometric quick-unlock recupera la `master_key` "principale"; se l'utente attiva il decoy la `master_key` del decoy NON è coperta da biometric. Documentare. **Proposta**: il bio sblocca solo il vault primario; il decoy richiede sempre passphrase manuale. Confermare.
4. **Relations UI**: kind selector mostra label tradotte? Sì, via ARB. Confermare.
5. **Decoy disclaimer legale**: testo va calibrato dal brand brief. UI deve esporre warning chiaro ("In alcune giurisdizioni la coercizione legale può rendere la plausible deniability inefficace.") prima di abilitare il toggle. Confermare wording in IT e EN.

---

## File Structure

**Nuovi `forthaven_core`:**
- `lib/src/vault/vault_format.dart` — costanti v4 (DECOY_FLAG, DECOY_LEN_A, DECOY_LEN_B)
- `lib/src/vault/vault_writer.dart` — opzione `decoyBlock: DecoyBlock?` per scrivere v4 con due payload
- `lib/src/vault/vault_reader.dart` — supporto v4 con trial decryption
- `lib/src/vault/decoy_block.dart` — wrapper su due payload distinti
- Test: `test/vault/vault_v4_test.dart`, `test/vault/decoy_test.dart`
- Golden: `test/vault/golden/vault_v4_decoy_canonical.haven`

**Nuovi `forthaven_ui`:**
- `lib/src/molecules/constellation_canvas.dart`
- `lib/src/molecules/constellation_node.dart`
- Test molecules

**Nuovi app:**
- `lib/screens/vault/constellation/constellation_screen.dart` — S09
- `lib/services/force_simulation.dart`
- `lib/services/decoy_vault_service.dart`
- `lib/screens/settings/decoy_setup_screen.dart`
- `lib/providers/relations_provider.dart`

**Aggiornamenti:**
- `lib/screens/vault/vault_home_screen.dart` — toggle Lista / Grafo nella topbar (riconnesso a route `/vault/constellation`)
- `lib/screens/settings/sections/advanced_section.dart` — Decoy toggle + setup wizard
- ARB files: nuove chiavi per S09 e decoy disclaimer

---

## Task 1: Bump formato a v4 con DecoyBlock opzionale

**Files:**
- Modify: `packages/forthaven_core/lib/src/vault/vault_format.dart`
- Create: `packages/forthaven_core/lib/src/vault/decoy_block.dart`
- Modify: `packages/forthaven_core/lib/src/vault/vault_writer.dart`
- Modify: `packages/forthaven_core/lib/src/vault/vault_reader.dart`
- Test corrispondenti

Layout v4 header (118 byte):

```
Offset  Size  Field             Value
0       8     MAGIC             "FORTHVEN"
8       2     FORMAT_VER        4
10      1     KDF_ID            0x01
11      16    KDF_PARAMS_A      Argon2 params for blocco A (passphrase reale)
27      32    SALT_A            random
59      1     AEAD_ID           0x01
60      1     COMPRESSION_ID    eredita v2
61      24    NONCE_A           random
85      8     CIPHERTEXT_LEN_A  uint64 BE
93      1     BIO_FLAG          0 o 1 (BIO solo per blocco A)
94      8     BIO_BLOCK_LEN     uint64 BE
102     1     DECOY_FLAG        0 = no decoy, 1 = decoy attivo
103     8     CIPHERTEXT_LEN_B  uint64 BE (0 if DECOY_FLAG=0)
111     16    KDF_PARAMS_B      Argon2 params for blocco B (passphrase decoy)
127     32    SALT_B            random (NEW: spostare offset)
                                ↑ ricalcolare layout, vedi nota sotto

[oh stop]
```

> ⚠️ **Stop nel task**: la mia bozza di header v4 sopra è **incoerente** (offset shift). Prima di scrivere codice, **rifai la mappa byte-per-byte su carta**, decidi:
> - Se duplicare anche `KDF_PARAMS`/`SALT` per il blocco B (cioè 2 KDF distinti) — più sicuro, perché un attaccante non sa nemmeno quanti pwd derivare; la formula header diventa lunga.
> - Oppure se condividere `KDF_PARAMS`/`SALT` con il blocco A (Argon2 derivato una volta sola, ma master_key_B = `Argon2(passphrase_B, SALT_A, KDF_PARAMS)`) — più snello, ma identifica i due ciphertext con la stessa salt.
>
> §5.4 del design doc è **a livello di schema**, non specifica. **Crea ADR `0003-decoy-vault-key-derivation.md`** con le due opzioni, scegli (mia raccomandazione: SALT separato + parametri condivisi → minor leak), ottieni OK utente, poi implementa.

Dopo OK ADR:
- Implementare `DecoyBlock` come {KDF_PARAMS_B (16) || SALT_B (32) || NONCE_B (24) || CIPHERTEXT_B (CT_LEN_B) || TAG_B (16)} appeso al file dopo il blocco A.
- VaultReader v4: prova prima blocco A; se `WrongPassphraseException` E `DECOY_FLAG=1`, prova blocco B; se entrambi falliscono, lancia `WrongPassphraseException` finale.
- Importante: il VaultReader **non deve mai esporre** se la passphrase ha matchato A o B; il chiamante (UI) sa solo "Vault unlocked" e setta lo stato di conseguenza.

Test:
- v4 con DECOY_FLAG=0 round-trip (compat con flusso v3 + decoy disabilitato).
- v4 con DECOY_FLAG=1: passphrase A apre vault A; passphrase B apre vault B; passphrase sbagliata fallisce.
- Tampering del DECOY_FLAG → AEAD fallisce per AAD mismatch.

Commit: `feat(vault): bump format to v4 with optional decoy block (ADR 0003)`

---

## Task 2: Force-directed simulation

**Files:**
- Create: `lib/services/force_simulation.dart`
- Test: `test/services/force_simulation_test.dart`

```dart
class ForceSimulation {
  ForceSimulation({
    this.kRepel = 8000.0,
    this.kSpring = 0.05,
    this.springLength = 120.0,
    this.damping = 0.85,
    this.centerStrength = 0.005,
    this.stopThreshold = 0.5,
  });

  final double kRepel;
  final double kSpring;
  final double springLength;
  final double damping;
  final double centerStrength;
  final double stopThreshold;

  bool _stopped = false;
  bool get isStopped => _stopped;

  /// Advance one step. Returns total kinetic energy.
  double step(List<NodeBody> nodes, List<EdgeRef> edges, Offset center, double dt) {
    if (_stopped) return 0;
    // Reset forces
    for (final n in nodes) n.fx = n.fy = 0;
    // Repulsion
    for (var i = 0; i < nodes.length; i++) {
      for (var j = i + 1; j < nodes.length; j++) {
        final a = nodes[i], b = nodes[j];
        final dx = a.x - b.x, dy = a.y - b.y;
        final dist2 = math.max(dx*dx + dy*dy, 0.01);
        final force = kRepel / dist2;
        final dist = math.sqrt(dist2);
        a.fx += force * dx / dist; a.fy += force * dy / dist;
        b.fx -= force * dx / dist; b.fy -= force * dy / dist;
      }
    }
    // Spring
    for (final e in edges) {
      final a = nodes[e.fromIndex], b = nodes[e.toIndex];
      final dx = b.x - a.x, dy = b.y - a.y;
      final dist = math.sqrt(dx*dx + dy*dy);
      final stretch = dist - springLength;
      final f = kSpring * stretch;
      if (dist > 0) {
        a.fx += f * dx / dist; a.fy += f * dy / dist;
        b.fx -= f * dx / dist; b.fy -= f * dy / dist;
      }
    }
    // Center attraction
    for (final n in nodes) {
      n.fx += (center.dx - n.x) * centerStrength;
      n.fy += (center.dy - n.y) * centerStrength;
    }
    // Integrate
    var totalKE = 0.0;
    for (final n in nodes) {
      n.vx = (n.vx + n.fx * dt) * damping;
      n.vy = (n.vy + n.fy * dt) * damping;
      n.x += n.vx * dt; n.y += n.vy * dt;
      totalKE += (n.vx*n.vx + n.vy*n.vy);
    }
    if (totalKE < stopThreshold) _stopped = true;
    return totalKE;
  }
}

class NodeBody {
  NodeBody({required this.x, required this.y});
  double x, y;
  double vx = 0, vy = 0;
  double fx = 0, fy = 0;
}

class EdgeRef {
  EdgeRef({required this.fromIndex, required this.toIndex});
  final int fromIndex;
  final int toIndex;
}
```

Test: 2 nodi + 0 edges → si separano; 2 nodi + 1 edge → convergono a `springLength`; energia totale → 0 con damping.

Commit: `feat(services): add force-directed simulation for constellation`

---

## Task 3: ConstellationCanvas widget

**Files:**
- Create: `packages/forthaven_ui/lib/src/molecules/constellation_canvas.dart`

API:
```dart
class ConstellationCanvas extends StatefulWidget {
  const ConstellationCanvas({
    required this.nodes,
    required this.edges,
    required this.tagColors,
    this.onNodeTap,
    this.onCreateRelation,
  });

  final List<ConstellationNode> nodes;
  final List<ConstellationEdge> edges;
  final Map<String, Color> tagColors;
  final void Function(String nodeId)? onNodeTap;
  final void Function(String fromId, String toId)? onCreateRelation;
}

class ConstellationNode {
  final String id;
  final String label;
  final String? primaryTagId;
  final int relationCount;
}

class ConstellationEdge {
  final String fromId;
  final String toId;
  final RelationKind kind;
}
```

Internamente:
- `Ticker` chiama `ForceSimulation.step` ogni frame
- `CustomPainter` disegna nodi (cerchi colorati con label), edges (linee con stile per kind: solid/linked, dashed/derived, dotted/alias)
- Drag su nodo → muove nodo (set velocity 0)
- Long-press → modalità "drag-to-create-relation"
- Pan & zoom via `InteractiveViewer` outer

Commit: `feat(ui): add ConstellationCanvas with physics-driven force-directed graph`

---

## Task 4: ConstellationScreen S09

**Files:**
- Create: `lib/screens/vault/constellation/constellation_screen.dart`
- Test
- Modify: `lib/routing/router.dart` aggiungi `/vault/constellation`
- Modify: `lib/screens/vault/desktop/vault_home_desktop.dart` topbar toggle ⊞ Lista / ◈ Grafo

UI:
- Topbar: ← Lista, titolo "Constellation", ricerca, ⚙, 🔒
- Body: ConstellationCanvas a tutto schermo + sidebar opzionale con filtri tag
- Sotto: zoom controls (⊕ ⊖ ⟲) ai 4 angoli
- Empty state: se entries < 3 → "Aggiungi più entry per vedere la costellazione"

Tap nodo → bottom sheet con dettagli entry + CTA "Apri entry" (naviga a entry detail).

Long-press nodo A → highlight + cursore drag → drop su nodo B → mostra menu kind (linked / derived / alias) → chiama `vaultNotifier.addRelation(...)`.

Commit: `feat(screen): add S09 constellation view with relation creation`

---

## Task 5: Relations provider + persistence

**Files:**
- Create: `lib/providers/relations_provider.dart`
- Modify: `lib/providers/vault_state.dart` aggiungere `addRelation` / `removeRelation`

`addRelation(Relation r)` → vault.relations + [r], scheduleWrite(). Simmetria: per `linked` e `alias` aggiungere automaticamente la reverse? Decisione: **No, le relations sono direzionali nel modello**. La UI di constellation tratta `linked` e `alias` come archi non orientati ma il modello mantiene from/to.

Test: aggiungi relation, verifica persiste in encoded vault, riapri verifica.

Commit: `feat(providers): add relations provider and CRUD ops on Vault`

---

## Task 6: DecoyVaultService

**Files:**
- Create: `lib/services/decoy_vault_service.dart`
- Test

```dart
class DecoyVaultService {
  /// Enable decoy: re-encrypt the file so it contains both the real
  /// vault (with current passphrase) and a decoy vault (with a NEW
  /// passphrase). Updates the file with FORMAT_VER=4 and DECOY_FLAG=1.
  Future<void> enable({
    required String vaultPath,
    required Vault realVault,
    required SecureBytes realPassphrase,
    required Vault decoyVault,
    required SecureBytes decoyPassphrase,
    required Argon2idParams params,
  }) async {
    // Encode v4 with both blocks. See VaultWriter API extended in Task 1.
  }

  Future<void> disable({
    required String vaultPath,
    required Vault realVault,
    required SecureBytes realPassphrase,
    required Argon2idParams params,
  }) async {
    // Re-encode without decoy block (v3 or v4 with DECOY_FLAG=0).
  }
}
```

Commit: `feat(services): add DecoyVaultService enable/disable`

---

## Task 7: Decoy setup wizard + Settings advanced section

**Files:**
- Create: `lib/screens/settings/decoy_setup_screen.dart`
- Create: `lib/screens/settings/sections/advanced_section.dart` (sostituisce stub M5)
- Modify ARB: nuove chiavi per disclaimer

Sezione AVANZATE in S12:
- "Decoy vault" toggle (off di default)
- Tap on → mostra **modal disclaimer** (richiede checkbox "Ho compreso i limiti legali") → naviga a decoy_setup_screen
- Tap off (se attivo) → conferma "Disabilitare il decoy ricodifica il file. Vuoi procedere?" → DecoyVaultService.disable

DecoySetupScreen wizard:
- Step 1: spiegazione, disclaimer ripetuto
- Step 2: input passphrase decoy + entropy meter (≥ 60 bit consigliato)
- Step 3: scelta contenuto decoy: "Crea vault esca vuoto" o "Importa entries plausibili" (con file picker per importare un decoy già preparato)
- Step 4: progress overlay durante re-encrypt
- Step 5: success + reminder "Ricorda entrambe le passphrase. Non c'è recovery."

Commit: `feat(settings): add Decoy vault setup wizard and disclaimer flow`

---

## Task 8: Toggle Lista/Grafo nella vault home + integration test

**Files:**
- Modify: `lib/screens/vault/desktop/vault_home_desktop.dart`
- Modify: `lib/screens/vault/mobile/vault_home_mobile.dart` (bottom-nav ◈ Grafo ora abilitato)
- Create: `integration_test/m6_constellation_test.dart`

Integration test:
1. Crea vault con 5 entries + 3 relations.
2. Naviga a constellation.
3. Verifica render dei 5 nodi.
4. Long-press nodo 1 + drop su nodo 2 + scegli "linked" → verifica nuova relation in `vault.relations`.
5. Lock + unlock + naviga a constellation → relation persistente.

Commit: `test(integration): add M6 constellation create-relation persistence test`

---

## Task 9: Decoy integration test

**Files:**
- Create: `integration_test/m6_decoy_test.dart`

Scenario:
1. Crea vault con 3 entries (vault reale).
2. Settings → AVANZATE → Decoy toggle on → wizard, passphrase decoy, vault esca vuoto.
3. Lock → unlock con passphrase reale → vede 3 entries.
4. Lock → unlock con passphrase decoy → vede 0 entries (decoy vuoto).
5. Lock → unlock con passphrase sbagliata → fallisce.

Commit: `test(integration): add M6 decoy plausible-deniability flow test`

---

## Task 10: Verifica finale + report

- [ ] `flutter analyze`, `flutter test`, `dart test` verdi.
- [ ] Integration test M6 verdi.
- [ ] Test manuale: vault con 50 entries + 30 relations, constellation rende fluido (60fps, stop dopo 3s).
- [ ] Decoy: vedere visualmente che il file resta una sola unit (un solo `.haven`) con dimensione raddoppiata.
- [ ] Report al user con ADR creati (almeno `0003`), commit.

**Non iniziare M7 senza OK esplicito.**

---

## Definition of Done — M6

- ConstellationCanvas con simulation force-directed che converge in <3s su 50 nodi.
- Pan/zoom desktop e pinch-to-zoom mobile.
- Creazione relations via long-press + drag.
- Persistenza relations nel vault file.
- Decoy vault feature flag funzionante con due passphrase distinte.
- Disclaimer legale visibile prima dell'attivazione decoy.
- Backward compat: vault v1/v2/v3 esistenti aprono correttamente.
- ADR 0003 (decoy key derivation) in stato accepted.
- Tutti i test verdi.
- Nessun TODO. Nessun print/debugPrint con segreti.

A fine M6: report al user. **Non iniziare M7 senza OK esplicito.**
