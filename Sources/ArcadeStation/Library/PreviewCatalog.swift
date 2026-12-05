import Foundation

/// Voci FITTIZIE (titoli inventati) per provare griglia, filtri e scheda
/// prima che la scansione ROM della Fase 4 sia attiva. Non sono giochi reali.
enum PreviewCatalog {
    static let games: [Game] = {
        let raw: [(String, String, Genre, String)] = [
            ("Neon Brawlers", "1992", .fighting, "Otto lottatori, un torneo sotto le luci al neon."),
            ("Street Justice Squad", "1990", .beatEmUp, "Tre eroi ripuliscono la città, un quartiere alla volta."),
            ("Pixel Jumper", "1986", .platform, "Salti millimetrici su piattaforme che crollano."),
            ("Turbo Sunset", "1988", .racing, "Corsa a perdifiato verso il tramonto sulla costa."),
            ("Star Defender", "1981", .shooter, "Difendi la base dalle ondate aliene."),
            ("Slam Court", "1993", .sports, "Basket due contro due con schiacciate impossibili."),
            ("Block Cascade", "1989", .puzzle, "Incastra i blocchi prima che tocchino il soffitto."),
            ("Maze Muncher", "1980", .classic, "Il labirinto, i fantasmi, i puntini: il classico dei classici."),
            ("Dragon Fist II", "1995", .fighting, "Il seguito più veloce, con combo a catena."),
            ("Bullet Storm 1999", "1999", .shooter, "Sparatutto verticale con pattern di proiettili infernali."),
            ("Gridiron Rush", "1991", .sports, "Football arcade a quattro giocatori."),
            ("Cave Runner", "1984", .platform, "Scava, corri e non farti schiacciare."),
        ]
        return raw.enumerated().map { index, item in
            Game(id: "preview_\(index)", title: item.0, year: item.1, manufacturer: "Anteprima",
                 genre: item.2, summary: item.3 + " (Voce di anteprima: non è un gioco reale.)",
                 emulator: .mame, status: index % 5 == 4 ? .missingBios : .ok,
                 romPath: nil, coverPath: nil, isPreview: true)
        }
    }()
}
