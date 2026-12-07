import XCTest
@testable import ArcadeStation

/// Test della scansione ROM con archivi ZIP veri creati al volo e un catalogo di prova.
final class RomScannerTests: XCTestCase {
    private var dir: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("as-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: dir)
    }

    // MARK: Utilità

    private func bytes(_ seed: String) -> Data { Data((seed + String(repeating: "#", count: 64)).utf8) }

    /// Crea un archivio ZIP con /usr/bin/zip (presente su ogni Mac).
    @discardableResult
    private func makeZip(_ name: String, files: [String: Data], in folder: URL? = nil) throws -> URL {
        let work = dir.appendingPathComponent("w-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
        for (f, d) in files { try d.write(to: work.appendingPathComponent(f)) }
        let out = (folder ?? dir).appendingPathComponent(name)
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
        p.currentDirectoryURL = work
        p.arguments = ["-q", "-X", out.path] + files.keys.sorted()
        try p.run(); p.waitUntilExit()
        XCTAssertEqual(p.terminationStatus, 0)
        try FileManager.default.removeItem(at: work)
        return out
    }

    private func rom(_ name: String, merged: Bool = false) -> [Any] {
        [CRC32.checksum(bytes(name)), bytes(name).count, name, merged ? 1 : 0]
    }

    /// Catalogo di prova: un gioco singolo, un padre con clone, un gioco Neo Geo con BIOS, un titolo C64.
    private func catalog() throws -> GameCatalog {
        let json: [String: Any] = [
            "version": 1,
            "fbneo": [
                ["n": "solo", "t": "Solo Game (World)", "y": "1990", "m": "Test", "g": "shooter",
                 "r": [rom("solo.1"), rom("solo.2")]],
                ["n": "parent", "t": "Parent Game", "y": "1991", "m": "Test", "g": "fighting",
                 "r": [rom("par.1"), rom("par.2")]],
                ["n": "clone", "t": "Parent Game (Japan)", "y": "1991", "m": "Test", "g": "fighting", "c": "parent", "o": "parent",
                 "r": [rom("clone.1"), rom("par.2", merged: true)]],
                ["n": "neogeo", "t": "Neo Geo", "y": "1990", "m": "SNK", "g": "classic", "b": 1,
                 "r": [rom("bios.1"), rom("bios.2")]],
                ["n": "ngame", "t": "Neo Game", "y": "1994", "m": "SNK", "g": "platform", "o": "neogeo",
                 "h": "Una descrizione di prova.",
                 "r": [rom("ng.1"), rom("bios.1", merged: true), rom("bios.2", merged: true)]],
            ],
            "mame2003plus": [
                ["n": "oldie", "t": "Oldie", "y": "1981", "m": "Test", "g": "classic", "r": [rom("old.1")]],
            ],
            "c64": [[CRC32.checksum(bytes("c64game")), "Great Game (Europe)"]],
        ]
        return try GameCatalog.load(json: JSONSerialization.data(withJSONObject: json))
    }

    private func scan() throws -> (games: [Game], report: ScanReport) {
        try RomScanner(catalog: catalog()).scan(folders: [dir])
    }

    private func game(_ id: String, _ games: [Game]) -> Game? { games.first { $0.id == id } }

    // MARK: Test

    func testCRC32KnownVector() {
        XCTAssertEqual(CRC32.checksum(Data("123456789".utf8)), 0xCBF4_3926)
    }

    func testZipDirectoryReadsNamesAndCRCs() throws {
        let url = try makeZip("x.zip", files: ["a.bin": bytes("a"), "b.bin": bytes("b")])
        let entries = try ZipDirectory(url: url).entries.sorted { $0.name < $1.name }
        XCTAssertEqual(entries.map { $0.name }, ["a.bin", "b.bin"])
        XCTAssertEqual(entries[0].crc, CRC32.checksum(bytes("a")))
        XCTAssertEqual(entries[1].size, UInt64(bytes("b").count))
    }

    func testCompleteSetIsPlayable() throws {
        try makeZip("solo.zip", files: ["solo.1": bytes("solo.1"), "solo.2": bytes("solo.2")])
        let (games, report) = try scan()
        let g = try XCTUnwrap(game("arcade:solo", games))
        XCTAssertEqual(g.status, .ok)
        XCTAssertEqual(g.title, "Solo Game")
        XCTAssertEqual(g.variant, "World")
        XCTAssertEqual(g.genre, .shooter)
        XCTAssertEqual(g.emulator, .fbneo)
        XCTAssertEqual(report.playable, 1)
    }

    func testRenamedFilesStillMatchByCRC() throws {
        try makeZip("solo.zip", files: ["renamed-a": bytes("solo.1"), "renamed-b": bytes("solo.2")])
        XCTAssertEqual(game("arcade:solo", try scan().games)?.status, .ok)
    }

    func testMissingFileIsIncomplete() throws {
        try makeZip("solo.zip", files: ["solo.1": bytes("solo.1")])
        let g = try XCTUnwrap(game("arcade:solo", try scan().games))
        XCTAssertEqual(g.status, .incomplete)
        XCTAssertEqual(g.missingFiles, ["solo.2"])
    }

    func testCloneUsesParentArchive() throws {
        try makeZip("parent.zip", files: ["par.1": bytes("par.1"), "par.2": bytes("par.2")])
        try makeZip("clone.zip", files: ["clone.1": bytes("clone.1")])
        let games = try scan().games
        XCTAssertEqual(game("arcade:clone", games)?.status, .ok)
        XCTAssertEqual(game("arcade:clone", games)?.parentSet, "parent")
        XCTAssertEqual(game("arcade:parent", games)?.status, .ok)
    }

    func testCloneWithoutParentIsIncomplete() throws {
        try makeZip("clone.zip", files: ["clone.1": bytes("clone.1")])
        XCTAssertEqual(game("arcade:clone", try scan().games)?.status, .incomplete)
    }

    func testMissingBiosIsReported() throws {
        try makeZip("ngame.zip", files: ["ng.1": bytes("ng.1")])
        let (games, report) = try scan()
        let g = try XCTUnwrap(game("arcade:ngame", games))
        XCTAssertEqual(g.status, .missingBios)
        XCTAssertEqual(g.requiredBios, "neogeo")
        XCTAssertEqual(report.bios.first?.name, "neogeo")
        XCTAssertEqual(report.bios.first?.present, false)
    }

    func testBiosPresentMakesGamePlayableAndIsNotListedAsGame() throws {
        try makeZip("ngame.zip", files: ["ng.1": bytes("ng.1")])
        try makeZip("neogeo.zip", files: ["bios.1": bytes("bios.1")])   // una variante del BIOS basta
        let (games, report) = try scan()
        XCTAssertEqual(game("arcade:ngame", games)?.status, .ok)
        XCTAssertNil(game("arcade:neogeo", games))
        XCTAssertEqual(report.bios.first?.present, true)
        XCTAssertEqual(game("arcade:ngame", games)?.summary, "Una descrizione di prova.")
    }

    func testMameOnlySetUsesMameCore() throws {
        try makeZip("oldie.zip", files: ["old.1": bytes("old.1")])
        XCTAssertEqual(game("arcade:oldie", try scan().games)?.emulator, .mame)
    }

    func testSevenZipIsUnverifiedButPlayable() throws {
        try Data("not really 7z".utf8).write(to: dir.appendingPathComponent("solo.7z"))
        let g = try XCTUnwrap(game("arcade:solo", try scan().games))
        XCTAssertEqual(g.status, .unknown)
        XCTAssertTrue(g.status.isPlayable)
    }

    func testC64FilesRecognizedByCRCAndByName() throws {
        try bytes("c64game").write(to: dir.appendingPathComponent("whatever.d64"))
        try bytes("homebrew").write(to: dir.appendingPathComponent("My_Homebrew (2021) [v1].prg"))
        try makeZip("zipped.zip", files: ["disk.t64": bytes("c64game2")])
        let games = try scan().games.filter { $0.system == .c64 }
        XCTAssertEqual(games.count, 3)
        XCTAssertTrue(games.contains { $0.title == "Great Game" && $0.variant == "Europe" })
        XCTAssertTrue(games.contains { $0.title == "My Homebrew" && $0.variant == "2021" })
        XCTAssertTrue(games.allSatisfy { $0.emulator == .vice && $0.status == .ok })
    }

    func testUnknownFilesAreReported() throws {
        try makeZip("mystery.zip", files: ["x.bin": bytes("x")])
        try Data().write(to: dir.appendingPathComponent("readme.txt"))
        let report = try scan().report
        XCTAssertEqual(report.unrecognized, ["mystery.zip"])
    }

    func testImporterNeverOverwritesAndRejectsOtherTypes() throws {
        let dest = dir.appendingPathComponent("dest", isDirectory: true)
        try FileManager.default.createDirectory(at: dest, withIntermediateDirectories: true)
        let a = try makeZip("solo.zip", files: ["solo.1": bytes("solo.1")])
        let exe = dir.appendingPathComponent("evil.sh")
        try Data("echo".utf8).write(to: exe)
        try Data("old".utf8).write(to: dest.appendingPathComponent("solo.zip"))
        let r = RomImporter.importFiles([a, exe], into: dest)
        XCTAssertEqual(r.skippedExisting, ["solo.zip"])
        XCTAssertEqual(r.rejected, ["evil.sh"])
        XCTAssertEqual(try Data(contentsOf: dest.appendingPathComponent("solo.zip")), Data("old".utf8))
    }

    func testGameDecodesOldSavedData() throws {
        let old = #"[{"id":"preview_1","title":"X","year":"1990","genre":"puzzle","summary":"s","emulator":"mame","status":"ok","isPreview":true}]"#
        let games = try JSONDecoder().decode([Game].self, from: Data(old.utf8))
        XCTAssertEqual(games.first?.system, .arcade)
        XCTAssertEqual(games.first?.emulator, .mame)
    }

    func testConsoleGamesDiscsAndBios() throws {
        RomScanner.playlistDirectory = FileManager.default.temporaryDirectory.appendingPathComponent("as-pl-\(UUID().uuidString)", isDirectory: true)
        let ps = dir.appendingPathComponent("PS1", isDirectory: true)
        try FileManager.default.createDirectory(at: ps, withIntermediateDirectories: true)
        try bytes("nes").write(to: dir.appendingPathComponent("Super Game (Europe).nes"))
        try bytes("snes").write(to: dir.appendingPathComponent("Snes Game (USA).sfc"))
        try makeZip("Pocket Game (Europe).zip", files: ["pocket.gba": bytes("gba")])
        // Disco singolo completo e uno con la traccia mancante.
        try Data("FILE \"One.bin\" BINARY\n  TRACK 01 MODE2/2352\n".utf8).write(to: ps.appendingPathComponent("One (Europe).cue"))
        try bytes("track").write(to: ps.appendingPathComponent("One.bin"))
        try Data("FILE \"Lost.bin\" BINARY\n".utf8).write(to: ps.appendingPathComponent("Lost.cue"))
        // Due dischi senza playlist → playlist creata dall'app.
        for n in 1...2 {
            try Data("FILE \"Big (Disc \(n)).bin\" BINARY\n".utf8).write(to: ps.appendingPathComponent("Big Game (Europe) (Disc \(n)).cue"))
            try bytes("d\(n)").write(to: ps.appendingPathComponent("Big (Disc \(n)).bin"))
        }
        // Playlist già presente: i suoi dischi non compaiono da soli.
        try Data("Saga A.chd\nSaga B.chd\n".utf8).write(to: ps.appendingPathComponent("Saga.m3u"))
        try bytes("a").write(to: ps.appendingPathComponent("Saga A.chd"))
        try bytes("b").write(to: ps.appendingPathComponent("Saga B.chd"))
        // .md: testo Markdown (ignorato) e ROM Mega Drive (con "SEGA" a 0x100).
        try Data("# note".utf8).write(to: dir.appendingPathComponent("README.md"))
        var md = Data(count: 0x200); md.replaceSubrange(0x100..<0x104, with: Data("SEGA".utf8))
        try md.write(to: dir.appendingPathComponent("Sonic Test.md"))
        try bytes("bios").write(to: ps.appendingPathComponent("SCPH5502.BIN"))

        let result = try scan()
        let games = result.games
        func find(_ t: String) -> Game? { games.first { $0.title == t } }
        XCTAssertEqual(find("Super Game")?.system, .nes)
        XCTAssertEqual(find("Super Game")?.emulator, .nestopia)
        XCTAssertEqual(find("Snes Game")?.emulator, .snes9x)
        XCTAssertEqual(find("Pocket Game")?.system, .gba)
        XCTAssertEqual(find("One")?.status, .ok)
        XCTAssertEqual(find("Lost")?.status, .incomplete)
        XCTAssertEqual(find("Lost")?.missingFiles, ["Lost.bin"])
        let big = try XCTUnwrap(find("Big Game"))
        XCTAssertTrue(big.romPath?.hasSuffix(".m3u") ?? false)
        XCTAssertEqual(RomScanner.m3uEntries(try String(contentsOfFile: big.romPath!, encoding: .utf8)).count, 2)
        XCTAssertEqual(games.filter { $0.system == .ps1 }.count, 4)   // One, Lost, Big Game, Saga
        XCTAssertNotNil(find("Saga"))
        XCTAssertEqual(find("Sonic Test")?.system, .megadrive)
        XCTAssertFalse(games.contains { $0.title == "README" })
        XCTAssertFalse(result.report.unrecognized.contains { $0.hasSuffix(".bin") || $0.hasSuffix(".md") })
        XCTAssertEqual(result.report.consoleBios?.count, 1)
        XCTAssertEqual(RomScanner.discNumber("FF (Europe) (Disc 3)")?.disc, 3)
    }

    func testFilesOfGameForRemoval() throws {
        let cue = dir.appendingPathComponent("Game (Disc 1).cue")
        try Data("FILE \"Game (Track 1).bin\" BINARY\nFILE \"Game (Track 2).bin\" BINARY\n".utf8).write(to: cue)
        let cue2 = dir.appendingPathComponent("Game (Disc 2).cue")
        try Data("FILE \"Game2.bin\" BINARY\n".utf8).write(to: cue2)
        let m3u = dir.appendingPathComponent("Game.m3u")
        try Data("Game (Disc 1).cue\nGame (Disc 2).cue\n".utf8).write(to: m3u)
        func g(_ url: URL) -> Game {
            Game(id: "ps1:" + url.path, title: "G", year: nil, manufacturer: nil, genre: .classic, summary: "",
                 emulator: .pcsx, status: .ok, romPath: url.path, coverPath: nil, platform: .ps1)
        }
        XCTAssertEqual(LibraryStore.files(of: g(cue)).map { $0.lastPathComponent },
                       ["Game (Disc 1).cue", "Game (Track 1).bin", "Game (Track 2).bin"])
        XCTAssertEqual(LibraryStore.files(of: g(m3u)).map { $0.lastPathComponent },
                       ["Game.m3u", "Game (Disc 1).cue", "Game (Track 1).bin", "Game (Track 2).bin", "Game (Disc 2).cue", "Game2.bin"])
        let nes = dir.appendingPathComponent("x.nes")
        XCTAssertEqual(LibraryStore.files(of: g(nes)), [nes])
    }
}
