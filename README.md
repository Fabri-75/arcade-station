# ARCADE STATION

La tua sala giochi personale per macOS: giochi **arcade** e **Commodore 64**, con libreria, copertine, generi, preferiti e cronologia. I giochi girano con **RetroArch** e i core **FinalBurn Neo**, **MAME 2003-Plus** e **VICE**, e si giocano con il controller **PS4 DualShock 4** (USB e Bluetooth).

- **Compatibilità:** macOS **10.15 Catalina** o successivo, Intel e Apple Silicon (app universale).
- **Nessuna ROM inclusa.** Usa solo ROM che possiedi legalmente o distribuite liberamente.
- Funziona offline. I dati restano in `~/Library/Application Support/ArcadeStation`.

## Installazione (versione di prova)

1. Apri la pagina **Actions** del repository, scegli l'ultima esecuzione verde di *Build macOS* e scarica l'artefatto **ArcadeStation-macOS**.
2. Estrai lo zip e trascina **ARCADE STATION.app** in **Applicazioni**.
3. Al primo avvio: **clic destro → Apri → Apri**. L'app non è firmata con un certificato Apple, quindi Gatekeeper lo chiede una sola volta.

## Stato dello sviluppo

| Fase | Contenuto | Stato |
|---|---|---|
| 1 | Analisi del Mac | ✅ [docs/FASE1_ANALISI_MAC.md](docs/FASE1_ANALISI_MAC.md) |
| 2 | Architettura | ✅ [docs/ARCHITETTURA.md](docs/ARCHITETTURA.md) |
| 3 | Interfaccia principale | ✅ |
| 4 | Libreria e scansione ROM (arcade + C64) | ✅ |
| 5 | Motore di emulazione (RetroArch: FBNeo, MAME 2003-Plus, VICE) | ✅ |
| 6 | DualShock 4 USB/Bluetooth | ✅ |
| 7 | Mappatura pulsanti e profili | ✅ |
| 8 | CRT, scanline, salvataggi, screenshot | ✅ test CI · **da provare sull'iMac** |
| 9 | Test reali | — |
| 10 | Versione finale installabile | — |

## Aggiungere i giochi

- **⚙ ROM → + AGGIUNGI CARTELLA**: scegli la cartella con i tuoi giochi. La scansione parte da sola e si ripete a ogni avvio.
- **★ GIOCHI GRATUITI**: scarica da mamedev.org 17 giochi arcade legali e gratuiti.
- Dove trovare altri giochi legali, anche per Commodore 64: [docs/GIOCHI_LEGALI.md](docs/GIOCHI_LEGALI.md).

## Provare l'interfaccia senza giochi

Menu **Sviluppo → Carica dati di anteprima interfaccia** riempie la griglia con giochi **fittizi** per provare filtri, ricerca, preferiti e scheda. **Sviluppo → Rimuovi dati di anteprima** li toglie.

Scorciatoie: **⌘F** cerca · **⌃⌘F** schermo intero · **Invio** o doppio clic avvia · **⌘O** aggiunge una cartella · **⌘G** Gestione ROM · **⌘R** aggiorna la libreria.

## Giocare

Seleziona un gioco e premi **▶ GIOCA** (oppure Invio o doppio clic): il gioco parte a schermo intero.

| Tasto | Funzione |
|---|---|
| Frecce | Movimento |
| X / Z (poi A, S) | Pulsanti 1, 2 (3, 4) |
| Invio | Start |
| Maiusc destro | Gettone (Insert Coin) |
| **Esc** | **Esci e torna alla libreria** |
| P | Pausa |
| F2 / F4 | Salva / carica lo stato |
| F8 | Screenshot |
| F1 | Menu di RetroArch |

### DualShock 4

USB o Bluetooth (Preferenze di Sistema → Bluetooth, tieni premuti SHARE + PS). ARCADE STATION legge il pad con GameController e lo passa a RetroArch (gamepad di rete locale, porte 55400/55401).

| Pad | Funzione |
|---|---|
| Croce, Cerchio, Quadrato, Triangolo, L1, R1 | Pulsanti di gioco |
| Croce direzionale / levetta sinistra | Movimento |
| SHARE | Gettone |
| OPTIONS | Start |
| **OPTIONS + SHARE tenuti 1 s** | **Esci e torna alla libreria** (configurabile nel menu Controller) |
| R3 (premi la levetta destra) | Salva lo stato |
| L3 (premi la levetta sinistra) | Carica l'ultimo stato |

**Rimappare i tasti:** menu *Controller → Configura tasti…* (⌘K) oppure il pulsante **🎮 TASTI** nella scheda del gioco.
I profili valgono per tutti i giochi, per un emulatore (FBNeo, MAME 2003-Plus, C64) o per un solo gioco: vince il più specifico.
Il preset *Picchiaduro 6 tasti* mette i pugni su ▢ △ R1 e i calci su ✕ ◯ R2 (FBNeo).

### Filtri, volume, salvataggi (Fase 8)

- *ARCADE STATION → Impostazioni di gioco…* (⌘,): filtro video (Scanline, CRT leggero, CRT curvo, CRT a fosfori), pixel perfetti, volume, scorciatoie dal pad.
- Scorciatoie con **SHARE tenuto premuto**: + R1 salva stato · + L1 carica l'ultimo stato · + ▢ screenshot · + △ pausa · + su/giù volume · + ✕ audio sì/no. SHARE da solo resta il gettone.
- Tastiera: F2/F4 stato, F8 screenshot, P pausa, F10 audio, F11/F12 volume.
- Scheda del gioco → **💾 SALVATI**: stati con miniatura (*Riprendi da qui*, *Elimina*) e screenshot.

Salvataggi, stati e screenshot si trovano in *Aiuto → Apri cartella screenshot e salvataggi*.
Al primo avvio l'emulatore viene copiato in `~/Library/Application Support/ArcadeStation/Emulators` (qualche secondo).

## Compilare

La compilazione avviene automaticamente su GitHub (runner macOS, target 10.15) a ogni push. In locale, su un Mac con Xcode 12.2 o successivo:

```bash
scripts/build_app.sh
```
