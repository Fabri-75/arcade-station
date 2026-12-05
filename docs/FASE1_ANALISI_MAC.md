# Fase 1 — Analisi dell'iMac di destinazione

| Voce | Valore | Conseguenza |
|---|---|---|
| Modello | iMac14,1 (iMac 21,5", fine 2013) | — |
| macOS | 10.15.x Catalina (build 19H2036) | Target 10.15 confermato |
| CPU | Intel Core i5-4570R Haswell, 4 core a 2,7 GHz, x86_64 | Serve solo il binario Intel; l'app resta universale |
| RAM | 8 GB | Sufficiente |
| GPU | Intel Iris Pro 5200, Metal (GPUFamily1 v4) | Filtri CRT BGFX su Metal; OpenGL come ripiego |
| Schermo | 1920 × 1080 | Card e scheda tarate per 1080p |
| Bluetooth | 4.0 LE, chipset Broadcom 20702 | DualShock 4 via Bluetooth supportato |
| Xcode / strumenti | Non installati | Compilazione su GitHub Actions (opzione A) |
| Homebrew | Non installato | Non necessario: tutto è incluso nel .app |
| Disco | 885 GB liberi | Nessun limite pratico |

## Prestazioni attese per l'emulazione (stima da verificare in Fase 9)

- **Fluidi:** classici anni '80, CPS1, CPS2, Neo Geo, Konami e Irem 2D, quasi tutto il 2D anni '90 (MAME e FBNeo).
- **Probabilmente fluidi:** CPS3 e la maggior parte dei titoli Sega System 16/32.
- **A rischio:** 3D pesante (Sega Model 2/3, Naomi, Namco System 22), troppo esigenti per un i5 Haswell in MAME.
