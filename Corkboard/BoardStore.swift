import Foundation
import Observation
import AppKit
import SwiftUI

/// Holds every card and saves the board to `board.json` in the chosen folder after
/// each change. It also checks the file every few seconds and reloads it when it
/// changes on disk (for example when Dropbox syncs an edit made on another Mac).
@Observable
final class BoardStore {
    /// All cards. Their order in this array is their order within each column.
    private(set) var cards: [Card] = []
    /// Projects, in the order they're shown.
    private(set) var projects: [Project] = []
    /// When set, only cards in this project are shown.
    private(set) var filterProjectID: UUID?
    var editor: EditorTarget?

    /// The folder that holds `board.json`.
    private(set) var folderURL: URL
    var boardFileURL: URL { folderURL.appendingPathComponent("board.json") }

    /// Whether finishing a task sets off confetti and a chime.
    private(set) var celebrateFinished: Bool
    /// Which set of column symbols to draw.
    private(set) var symbolStyle: SymbolStyle
    /// How cards show their project.
    private(set) var projectDisplay: ProjectDisplay
    /// Font family for cards and the editor ("System" for the system font).
    private(set) var fontFamily: String
    /// Card title size in points; other text scales with it.
    private(set) var textSize: Double
    /// When the current confetti burst started (nil when none is showing).
    private(set) var confettiStart: Date?

    /// The main window's undo manager (Edit › Undo, Command+Z).
    @ObservationIgnored weak var undoManager: UndoManager?

    private static let folderKey = "boardFolderPath"
    private static let celebrateKey = "celebrateFinished"
    private static let symbolStyleKey = "symbolStyle"
    private static let projectDisplayKey = "projectDisplay"
    private static let fontFamilyKey = "fontFamily"
    private static let textSizeKey = "textSize"
    static let systemFontName = "System"
    static let defaultTextSize = 13.0
    @ObservationIgnored private var lastKnownModification: Date?
    @ObservationIgnored private var watchTimer: Timer?

    static var defaultFolder: URL {
        FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Corkboard", isDirectory: true)
    }

    /// The Dropbox folder, if one is found in the usual places.
    static var dropboxFolder: URL? {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let candidates = [
            home.appendingPathComponent("Library/CloudStorage/Dropbox", isDirectory: true),
            home.appendingPathComponent("Dropbox", isDirectory: true),
        ]
        return candidates.first { FileManager.default.fileExists(atPath: $0.path) }
    }

    init() {
        if let path = UserDefaults.standard.string(forKey: Self.folderKey) {
            folderURL = URL(fileURLWithPath: path, isDirectory: true)
        } else {
            folderURL = Self.defaultFolder
        }
        celebrateFinished = UserDefaults.standard.object(forKey: Self.celebrateKey) as? Bool ?? true
        let defaults = UserDefaults.standard
        symbolStyle = defaults.string(forKey: Self.symbolStyleKey)
            .flatMap(SymbolStyle.init(rawValue:)) ?? .moon
        projectDisplay = defaults.string(forKey: Self.projectDisplayKey)
            .flatMap(ProjectDisplay.init(rawValue:)) ?? .dot
        fontFamily = defaults.string(forKey: Self.fontFamilyKey) ?? "Futura"
        textSize = defaults.object(forKey: Self.textSizeKey) as? Double ?? Self.defaultTextSize
        try? FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
        load(isFirstLoad: true)

        watchTimer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
            self?.reloadIfChangedOnDisk()
        }
    }

    // MARK: Queries

    /// The cards shown in a column (respecting the project filter, if any).
    func cards(in status: CardStatus) -> [Card] {
        cards.filter { card in
            card.status == status
                && (filterProjectID.map { card.projectIDs.contains($0) } ?? true)
        }
    }

    /// The card's projects, in the order they appear in Settings.
    func projects(for card: Card) -> [Project] {
        projects.filter { card.projectIDs.contains($0.id) }
    }

    var filterProject: Project? { project(with: filterProjectID) }

    // MARK: Filtering

    func setFilter(_ projectID: UUID?) {
        filterProjectID = projectID
    }

    func card(with id: UUID) -> Card? {
        cards.first { $0.id == id }
    }

    func project(with id: UUID?) -> Project? {
        guard let id else { return nil }
        return projects.first { $0.id == id }
    }

    /// The font to use at a given base size, in the chosen family and text size.
    func font(_ size: CGFloat, bold: Bool = false, scaled: Bool = true) -> Font {
        let points = scaled ? size * CGFloat(textSize / Self.defaultTextSize) : size
        let font: Font = fontFamily == Self.systemFontName
            ? .system(size: points)
            : .custom(fontFamily, size: points)
        return bold ? font.weight(.bold) : font
    }

    // MARK: Changes (each one can be undone)

    func add(title: String, notes: String, status: CardStatus = .todo, projectIDs: [UUID] = []) {
        registerUndo("Add Task")
        var card = Card(title: title, notes: notes, status: status)
        card.projectIDs = projectIDs
        card.movedAt = Date()
        if status == .finished { card.finishedAt = Date() }
        cards.append(card)
        save()
        if status == .finished { celebrate() }
    }

    func update(_ id: UUID, title: String, notes: String, status: CardStatus, projectIDs: [UUID]) {
        guard let index = cards.firstIndex(where: { $0.id == id }) else { return }
        registerUndo("Edit Task")
        cards[index].title = title
        cards[index].notes = notes
        cards[index].projectIDs = projectIDs
        let justFinished = cards[index].status != status
            && performMove(id, to: status, near: nil)
        save()
        if justFinished { celebrate() }
    }

    func delete(_ id: UUID) {
        guard cards.contains(where: { $0.id == id }) else { return }
        registerUndo("Delete Task")
        cards.removeAll { $0.id == id }
        save()
    }

    /// Moves a card into `status`. With `target`, the card lands next to that card
    /// (above it, or below it when dragged downward within the same column);
    /// without one, it goes to the bottom of the column.
    func move(_ id: UUID, to status: CardStatus, near target: UUID? = nil) {
        guard id != target, cards.contains(where: { $0.id == id }) else { return }
        registerUndo("Move Task")
        let justFinished = performMove(id, to: status, near: target)
        save()
        if justFinished { celebrate() }
    }

    /// Does the actual move without saving or registering undo.
    /// Returns true if the card has just arrived in Finished.
    @discardableResult
    private func performMove(_ id: UUID, to status: CardStatus, near target: UUID?) -> Bool {
        guard let from = cards.firstIndex(where: { $0.id == id }) else { return false }

        let targetIndexBefore = target.flatMap { t in cards.firstIndex { $0.id == t } }
        let movingDown = targetIndexBefore.map { from < $0 && cards[from].status == status } ?? false

        var card = cards.remove(at: from)
        let changedColumn = card.status != status
        let justFinished = status == .finished && changedColumn
        card.status = status
        if changedColumn { card.movedAt = Date() }
        if justFinished {
            card.finishedAt = Date()
        } else if status != .finished {
            card.finishedAt = nil
        }

        if let target, let to = cards.firstIndex(where: { $0.id == target }) {
            cards.insert(card, at: movingDown ? to + 1 : to)
        } else if let last = cards.lastIndex(where: { $0.status == status }) {
            cards.insert(card, at: last + 1)
        } else {
            cards.append(card)
        }
        return justFinished
    }

    // MARK: Projects

    /// Creates a project and returns it.
    @discardableResult
    func addProject(name: String, color: ProjectColor) -> Project {
        registerUndo("New Project")
        let project = Project(name: name, color: color)
        projects.append(project)
        save()
        return project
    }

    func renameProject(_ id: UUID, to name: String) {
        guard let index = projects.firstIndex(where: { $0.id == id }) else { return }
        projects[index].name = name
        save()
    }

    func setProjectColor(_ id: UUID, to color: ProjectColor) {
        guard let index = projects.firstIndex(where: { $0.id == id }) else { return }
        projects[index].color = color
        save()
    }

    /// Deletes a project. Its tasks stay on the board, with no project.
    func deleteProject(_ id: UUID) {
        registerUndo("Delete Project")
        projects.removeAll { $0.id == id }
        for index in cards.indices {
            cards[index].projectIDs.removeAll { $0 == id }
        }
        if filterProjectID == id { filterProjectID = nil }
        save()
    }

    func cardCount(inProject id: UUID) -> Int {
        cards.filter { $0.projectIDs.contains(id) }.count
    }

    /// The first colour no project uses yet (or blue, if all are taken).
    var nextFreeProjectColor: ProjectColor {
        let used = Set(projects.map(\.color))
        return ProjectColor.allCases.first { !used.contains($0) } ?? .blue
    }

    // MARK: Undo

    /// Records the board as it is now, so the change about to happen can be undone.
    private func registerUndo(_ name: String) {
        let cardsBefore = cards, projectsBefore = projects
        undoManager?.registerUndo(withTarget: self) { store in
            store.restore(cards: cardsBefore, projects: projectsBefore, actionName: name)
        }
        undoManager?.setActionName(name)
    }

    /// Puts back an earlier board, and records the current one so it can be redone.
    private func restore(cards: [Card], projects: [Project], actionName: String) {
        registerUndo(actionName)
        self.cards = cards
        self.projects = projects
        if project(with: filterProjectID) == nil { filterProjectID = nil }
        save()
    }

    // MARK: Appearance

    func setSymbolStyle(_ style: SymbolStyle) {
        symbolStyle = style
        UserDefaults.standard.set(style.rawValue, forKey: Self.symbolStyleKey)
    }

    func setProjectDisplay(_ display: ProjectDisplay) {
        projectDisplay = display
        UserDefaults.standard.set(display.rawValue, forKey: Self.projectDisplayKey)
    }

    func setFontFamily(_ family: String) {
        fontFamily = family
        UserDefaults.standard.set(family, forKey: Self.fontFamilyKey)
    }

    func setTextSize(_ size: Double) {
        textSize = size
        UserDefaults.standard.set(size, forKey: Self.textSizeKey)
    }

    // MARK: Celebration

    func setCelebrateFinished(_ on: Bool) {
        celebrateFinished = on
        UserDefaults.standard.set(on, forKey: Self.celebrateKey)
    }

    private func celebrate() {
        guard celebrateFinished else { return }
        let start = Date()
        confettiStart = start
        NSSound(named: NSSound.Name("Glass"))?.play()
        DispatchQueue.main.asyncAfter(deadline: .now() + ConfettiView.duration + 0.1) { [weak self] in
            if self?.confettiStart == start { self?.confettiStart = nil }
        }
    }

    // MARK: Save location

    func hasBoard(in folder: URL) -> Bool {
        FileManager.default.fileExists(atPath: folder.appendingPathComponent("board.json").path)
    }

    /// Switches to a new folder.
    /// - `useExistingBoard: true` loads the board already in that folder.
    /// - `useExistingBoard: false` writes the current board there; any board.json
    ///   already in the folder is first renamed to a dated backup.
    /// The board in the old folder is left where it was.
    func changeFolder(to newFolder: URL, useExistingBoard: Bool) {
        let fm = FileManager.default
        try? fm.createDirectory(at: newFolder, withIntermediateDirectories: true)
        let newFile = newFolder.appendingPathComponent("board.json")

        if !useExistingBoard, fm.fileExists(atPath: newFile.path) {
            let backup = newFolder.appendingPathComponent("board-replaced-\(Self.timestamp()).json")
            try? fm.moveItem(at: newFile, to: backup)
        }

        folderURL = newFolder
        UserDefaults.standard.set(newFolder.path, forKey: Self.folderKey)

        if useExistingBoard {
            undoManager?.removeAllActions()
            load(isFirstLoad: true)
        } else {
            save()
        }
    }

    // MARK: Persistence

    private func modificationDate() -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: boardFileURL.path))?[.modificationDate] as? Date
    }

    private func reloadIfChangedOnDisk() {
        guard let modified = modificationDate(), modified != lastKnownModification else { return }
        load(isFirstLoad: false)
    }

    private func load(isFirstLoad: Bool) {
        guard FileManager.default.fileExists(atPath: boardFileURL.path) else {
            if isFirstLoad { cards = []; projects = [] }
            return
        }
        do {
            let data = try Data(contentsOf: boardFileURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let loaded: BoardFile
            if let file = try? decoder.decode(BoardFile.self, from: data) {
                loaded = file
            } else {
                // Boards saved before projects existed are a plain list of cards.
                loaded = BoardFile(version: 1, projects: [], cards: try decoder.decode([Card].self, from: data))
            }
            if loaded.cards != cards || loaded.projects != projects {
                cards = loaded.cards
                projects = loaded.projects
                if project(with: filterProjectID) == nil { filterProjectID = nil }
                // Undoing past a change synced from another Mac would silently revert it.
                if !isFirstLoad { undoManager?.removeAllActions() }
            }
            lastKnownModification = modificationDate()
        } catch {
            // While the app is running, a failed read is usually a sync still in
            // progress: keep the current board and try again on the next check.
            guard isFirstLoad else { return }
            // At startup, keep the unreadable file rather than overwriting it later.
            let backup = folderURL.appendingPathComponent("board-unreadable-\(Self.timestamp()).json")
            try? FileManager.default.moveItem(at: boardFileURL, to: backup)
            cards = []
            projects = []
            print("Corkboard: could not read board.json (\(error)); moved it to \(backup.path)")
        }
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            let file = BoardFile(version: 2, projects: projects, cards: cards)
            try encoder.encode(file).write(to: boardFileURL, options: .atomic)
            lastKnownModification = modificationDate()
        } catch {
            print("Corkboard: failed to save board: \(error)")
        }
    }

    private static func timestamp() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd-HHmmss"
        return f.string(from: Date())
    }
}
