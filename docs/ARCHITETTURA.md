# Architettura di ARCADE STATION

## Scelte tecnologiche

- **Interfaccia:** Swift 5 + AppKit, con target macOS 10.15. SwiftUI su 10.15 è troppo limitato (mancano `LazyVGrid`, `@StateObject` e il ciclo di vita `App`).
- **Motore di emulazione:** **RetroArch 1.22.2** (x86_64), incluso nell'app e avviato come **processo separato**, con un modulo (core) per ogni sistema:

| Core | Uso | macOS minimo (verificato in CI) |
|---|---|---|
| `fbneo_libretro` | Arcade principale: CPS1/2/3, Neo Geo, Konami, Sega, Toaplan, Cave… | 10.9 |
| `mame2003_plus_libretro` | Arcade non coperto da FBNeo (set MAME 0.78) | 10.7 |
| `vice_x64sc_libretro` | Commodore 64 | 10.9 |
| `mame_libretro` (opzionale, futuro) | MAME moderno per i set più recenti | 10.15 |
| RetroArch 1.22.2 | Frontend che esegue i core | 10.13 |

**Perché non MAME standalone:** le versioni ufficiali di MAME per Mac richiedono macOS 11, e quelle Intel dalla 0.262 macOS 14. Il core libretro di MAME moderno è compilato invece per 10.15, quindi resta un'opzione per il futuro.

**Perché un processo separato:** un crash dell'emulatore non chiude la libreria. Inoltre emulatore e app si aggiornano in modo indipendente.

## Moduli

| Cartella | Responsabilità |
|---|---|
| `UI/` | Finestre, griglia adattiva, scheda gioco, Gestione ROM, tema neon |
| `Library/` | Modello `Game`, `LibraryStore` (catalogo, preferiti, cronologia, scansione in background) |
| `Roms/` | `GameCatalog`, `RomScanner`, `ZipDirectory`, `CRC32`, `RomImporter`, `FreeGames` |
| `Emulation/` (Fase 5) | `EmulatorBackend` → avvio di RetroArch con il core giusto, configurazione dedicata, uscita |
| `Input/` | Stato del controller; Fase 6: DualShock 4, combinazione di uscita |
| `Support/` | Percorsi, salvataggio JSON atomico, modalità di verifica CI |

## Riconoscimento delle ROM

- **Catalogo (`Resources/catalog.bin`):** generato in fase di build da `scripts/gen_catalog.py` a partire da fonti open source:
  - DAT di FinalBurn Neo;
  - XML di MAME 2003-Plus;
  - `catver.ini` (generi);
  - `history.dat` (descrizioni, arcade-history.com, uso non commerciale);
  - database Commodore 64 di libretro.
- **Arcade:** il nome dell'archivio (`sf2.zip`) individua il gioco. L'app legge l'indice dello ZIP senza decomprimerlo e confronta i CRC con il catalogo, seguendo la catena clone → padre → BIOS. Gli stati possibili sono **Pronto**, **ROM incompleta**, **BIOS mancante** e **Non verificabile** (archivi .7z).
- **Commodore 64:** `.d64 .t64 .prg .crt .tap .g64 .d71 .d81 .p00 .x64 .nib`, anche dentro uno `.zip`. Il titolo viene dal CRC (database libretro) o, in mancanza, dal nome del file.

## Verifica automatica (GitHub Actions, ad ogni modifica)

1. Test unitari (`swift test`): ZIP, CRC, completezza dei set, cloni, BIOS, C64, importazione sicura.
2. Generazione del catalogo e compilazione dell'app universale. La build fallisce se il binario Intel richiede più di macOS 10.15 o dipende da librerie non di sistema.
3. Avvio reale dell'app: scansione dei giochi gratuiti di mamedev.org e screenshot.

## Uscita dal gioco

Il tasto PS non è leggibile su Catalina. La combinazione predefinita sarà **Options + Share tenuti premuti per 1 secondo**, configurabile.
