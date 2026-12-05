import Foundation

/// Dati dell'utente separati dal catalogo giochi.
struct UserData: Codable {
    var favorites: Set<String> = []
    var recent: [String] = []            // id, il più recente per primo
    var playCount: [String: Int] = [:]
    var romFolders: [String] = []
}

/// Sorgente unica di verità per libreria, preferiti e cronologia.
final class LibraryStore {
    static let didChange = Notification.Name("LibraryStoreDidChange")
    static let maxRecent = 20

    private(set) var games: [Game] = []
    private(set) var user = UserData()
    private var saveScheduled = false

    // MARK: Caricamento / salvataggio

    func load() {
        games = JSONStorage.load([Game].self, from: AppPaths.libraryFile) ?? []
        user = JSONStorage.load(UserData.self, from: AppPaths.userDataFile) ?? UserData()
        notify()
    }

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

    func setRomFolders(_ folders: [String]) {
        user.romFolders = folders
        changed()
    }

    func replaceGames(_ newGames: [Game]) {
        games = newGames.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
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
