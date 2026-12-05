# Architettura di ARCADE STATION

## Scelta tecnologica

**Swift 5 + AppKit, target macOS 10.15.** Gli emulatori girano come **processi separati**, inclusi nel bundle.

- **SwiftUI scartato:** su 10.15 esiste solo SwiftUI 1.0, senza `LazyVGrid`, `@StateObject` né ciclo di vita `App` (arrivano con macOS 11).
- **Tauri / Electron scartati:** più pesanti e con più dipendenze, senza alcun vantaggio su un solo Mac.
- **Emulatori come processi esterni:** un crash dell'emulatore non chiude la libreria, ed è possibile aggiornare MAME senza ricompilare l'app.

## Moduli

| Cartella | Responsabilità |
|---|---|
| `UI/` | Finestre, griglia, scheda gioco, tema neon |
| `Library/` | Modello `Game`, `LibraryStore` (catalogo, preferiti, cronologia) |
| `RomManager/` (Fase 4) | Scansione cartelle, `mame -listxml` / `-verifyroms`, BIOS, generi da `catver.ini` |
| `Emulation/` (Fase 5) | Protocollo `EmulatorBackend`; `MAMEBackend`, `FBNeoBackend` (RetroArch + core) |
| `Input/` | Stato controller (GameController) → Fase 6: SDL2 per il DS4 via USB/BT e la combinazione di uscita |
| `Profiles/` (Fase 7) | Mappature globali, per emulatore o per gioco → generazione dei `.cfg` di MAME e RetroArch |
| `Support/` | Percorsi, salvataggio JSON atomico |

## Matrice di compatibilità con macOS 10.15

| Componente | Versione | 10.15 | Note |
|---|---|---|---|
| Swift / AppKit | Swift 5, SDK recente | ✅ | Target 10.15: il compilatore blocca le API più recenti |
| Runtime Swift | di sistema | ✅ | Incluso in macOS 10.14.4 e successive; niente async/await |
| GameController | di sistema | ✅ | DS4 riconosciuto; tasto PS solo da macOS 11, quindi non usato |
| SDL2 | 2.30 o successiva | ✅ | Richiede 10.11 o successiva; HID diretto per il DS4 via USB e BT |
| MAME | da fissare | ⚠️ | Si sceglie l'ultima versione che gira su 10.15, oppure la si compila con target 10.15 |
| RetroArch + fbneo | 1.x | ✅ | Richiede 10.13 o successiva |
| Shader CRT | BGFX di MAME | ✅ | Metal o OpenGL |

## Uscita dal gioco

Il tasto PS non è leggibile su Catalina. La combinazione predefinita è **Options + Share tenuti premuti per 1 secondo**, ed è configurabile. ARCADE STATION la intercetta, chiude MAME in modo pulito (salvando NVRAM e configurazione) e torna alla libreria.
