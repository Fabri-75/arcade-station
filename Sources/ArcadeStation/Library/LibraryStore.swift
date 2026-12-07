import Foundation

/// Dati dell'utente separati dal catalogo giochi.
struct UserData: Codable {
    var favorites: Set<String> = []
    var recent: [String] = []            // id, il più recente per primo
    var playCount: [String: Int] = [:]
    var playSeconds: [String: Double]? = [:]
    var romFolders: [String] = []
    var emulatorOverride: [String: String]? = [:]   // id gioco → emulatore scelto a mano
}

/// Sorgente unica di verità per libreria, preferiti e cronologia.
final class LibraryStore {
    static let didChange = Notification.Name("LibraryStoreDidChange")
    static let scanProgress = Notification.Name("LibraryStoreScanProgress")
    static let maxRecent = 20

    private(set) var games: [Game] = []
    private(set) var user = UserData()
    private(set) var lastReport: ScanReport?
    private(set) var isScanning = false
    private(set) var scanFraction: Double = 0
    private(set) var catalogError: String?
    private var saveScheduled = false
    private var catalog: GameCatalog?
    private let workQueue = DispatchQueue(label: "arcadestation.scan", qos: .userInitiated)

    // MARK: Caricamento / salvataggio

    func load() {
        user = JSONStorage.load(UserData.self, from: AppPaths.userDataFile) ?? UserData()
        games = applyOverrides(JSONStorage.load([Game].self, from: AppPaths.libraryFile) ?? [])
        lastReport = JSONStorage.load(ScanReport.self, from: AppPaths.scanReportFile)
        notify()
    }

    // MARK: Scansione ROM

    /// Scansiona le cartelle ROM in background e sostituisce i giochi reali della libreria.
    /// Preferiti e cronologia restano (gli id dei giochi sono stabili).
    func rescan(completion: ((ScanReport?) -> Void)? = nil) {
        guard !isScanning else { return }
        let folders = user.romFolders.map { URL(fileURLWithPath: $0, isDirectory: true) }
        guard !folders.isEmpty else { completion?(nil); return }
        isScanning = true
        scanFraction = 0
        postProgress(0, "")
        workQueue.async { [weak self] in
            guard let self = self else { return }
            if self.catalog == nil {
                do {
                    let c = try GameCatalog.loadBundled()
                    self.catalog = c
                    AppLog.write("Catalogo caricato: fbneo=\(c.fbneo.count) mame=\(c.mame.count) c64=\(c.c64.count)")
                } catch {
                    AppLog.write("Catalogo NON caricato: \(error) (bundle: \(Bundle.main.bundlePath))")
                    self.catalog = GameCatalog.empty
                    DispatchQueue.main.async { self.catalogError = "Catalogo giochi non trovato nell'app: solo i giochi C64 verranno riconosciuti per nome." }
                }
            }
            let scanner = RomScanner(catalog: self.catalog ?? .empty)
            var lastPost = Date.distantPast
            let result = scanner.scan(folders: folders) { fraction, item in
                guard Date().timeIntervalSince(lastPost) > 0.1 || fraction >= 1 else { return }
                lastPost = Date()
                DispatchQueue.main.async { self.scanFraction = fraction; self.postProgress(fraction, item) }
            }
            let r = result.report
            if let bios = r.consoleBios { RomScanner.installConsoleBios(bios, into: RetroArchConfig.systemDirectory) }
            AppLog.write("Scansione \(folders.map { $0.path }): pronti=\(r.playable) incompleti=\(r.incomplete) senzaBIOS=\(r.missingBios) nonverificabili=\(r.unverified) nonriconosciuti=\(r.unrecognized.count) errori=\(r.errors)")
            DispatchQueue.main.async {
                let preview = self.games.filter { $0.isPreview }
                self.isScanning = false
                self.lastReport = result.report
                JSONStorage.save(result.report, to: AppPaths.scanReportFile)
                self.replaceGames(result.games + preview)
                self.postProgress(1, "")
                completion?(result.report)
            }
        }
    }

    private func postProgress(_ fraction: Double, _ item: String) {
        NotificationCenter.default.post(name: LibraryStore.scanProgress, object: self,
                                        userInfo: ["fraction": fraction, "item": item])
    }

    func addRomFolder(_ path: String) {
        guard !user.romFolders.contains(path) else { return }
        user.romFolders.append(path)
        changed()
    }

    func removeRomFolder(_ path: String) {
        user.romFolders.removeAll { $0 == path }
        changed()
    }

    var gamesNeedingAttention: [Game] { games.filter { !$0.status.isPlayable && !$0.isPreview } }

    func saveNow() {
        JSONStorage.save(games, to: AppPaths.libraryFile)
        JSONStorage.save(user, to: AppPaths.userDataFile)
    }

    private func scheduleSave() {
        guard !saveScheduled else { return }
        saveScheduled = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.saveScheduled = false
            self?.saveNow()
        }
    }

    private func notify() {
        NotificationCenter.default.post(name: LibraryStore.didChange, object: self)
    }

    private func changed() {
        scheduleSave()
        notify()
    }

    // MARK: Query

    func game(withID id: String) -> Game? { games.first { $0.id == id } }

    func isFavorite(_ game: Game) -> Bool { user.favorites.contains(game.id) }

    var recentGames: [Game] { user.recent.compactMap { game(withID: $0) } }

    var favoriteGames: [Game] {
        games.filter { user.favorites.contains($0.id) }.sorted { $0.title < $1.title }
    }

    // MARK: Modifiche

    /// Emulatore scelto a mano per un gioco arcade (nil = automatico).
    func setEmulator(_ kind: EmulatorKind?, for game: Game) {
        var map = user.emulatorOverride ?? [:]
        map[game.id] = kind?.rawValue
        user.emulatorOverride = map
        games = applyOverrides(games)
        AppLog.write("Emulatore per \(game.title): \(kind?.displayName ?? "automatico")")
        changed()
    }

    func hasEmulatorOverride(_ game: Game) -> Bool { user.emulatorOverride?[game.id] != nil }

    private func applyOverrides(_ list: [Game]) -> [Game] {
        list.map { g in
            var g = g
            let auto = g.autoEmulator ?? g.emulator
            if let raw = user.emulatorOverride?[g.id], let k = EmulatorKind(rawValue: raw), g.emulatorOptions?[raw] != nil {
                g.emulator = k
            } else {
                g.emulator = auto
            }
            return g
        }
    }

    func toggleFavorite(_ game: Game) {
        if user.favorites.contains(game.id) { user.favorites.remove(game.id) } else { user.favorites.insert(game.id) }
        changed()
    }

    func recordPlayed(_ game: Game) {
        user.recent.removeAll { $0 == game.id }
        user.recent.insert(game.id, at: 0)
        if user.recent.count > LibraryStore.maxRecent { user.recent.removeLast(user.recent.count - LibraryStore.maxRecent) }
        user.playCount[game.id, default: 0] += 1
        changed()
    }

    func addPlayTime(_ seconds: TimeInterval, to game: Game) {
        guard seconds > 0 else { return }
        var map = user.playSeconds ?? [:]
        map[game.id, default: 0] += seconds
        user.playSeconds = map
        changed()
    }

    func setRomFolders(_ folders: [String]) {
        user.romFolders = folders
        changed()
    }

    func replaceGames(_ newGames: [Game]) {
        games = applyOverrides(newGames).sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        changed()
    }

    // MARK: Dati di anteprima (solo per verificare l'interfaccia in Fase 3)

    func loadPreviewCatalog() {
        let real = games.filter { !$0.isPreview }
        replaceGames(real + PreviewCatalog.games)
    }

    func clearPreviewCatalog() {
        let previewIDs = Set(PreviewCatalog.games.map { $0.id })
        user.favorites.subtract(previewIDs)
        user.recent.removeAll { previewIDs.contains($0) }
        replaceGames(games.filter { !$0.isPreview })
    }
}
