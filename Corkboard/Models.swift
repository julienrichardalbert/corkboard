import SwiftUI

/// The five columns of the board, in display order.
enum CardStatus: String, Codable, CaseIterable, Identifiable {
    case todo, started, doing, finished, killed

    var id: String { rawValue }

    /// The column's name: shown as a tooltip and read by VoiceOver, not drawn on the board.
    var title: String {
        switch self {
        case .todo: "To Do"
        case .started: "Started"
        case .doing: "Doing"
        case .finished: "Finished"
        case .killed: "Killed"
        }
    }

    /// The symbol drawn for this column in the chosen set.
    func symbol(_ style: SymbolStyle) -> String {
        let index = CardStatus.allCases.firstIndex(of: self) ?? 0
        return style.symbols[index]
    }

    /// Used only for the highlight while a card is dragged over the column.
    var color: Color {
        switch self {
        case .todo: Color(red: 0.93, green: 0.70, blue: 0.10)
        case .started: Color(red: 0.20, green: 0.48, blue: 0.85)
        case .doing: Color(red: 0.93, green: 0.42, blue: 0.13)
        case .finished: Color(red: 0.22, green: 0.62, blue: 0.36)
        case .killed: Color(red: 0.55, green: 0.50, blue: 0.47)
        }
    }

    /// Whether cards here are still waiting on you, so their paper ages.
    var isOpen: Bool { self == .todo || self == .started || self == .doing }
}

/// The sets of column symbols to choose from in Settings.
enum SymbolStyle: String, CaseIterable, Identifiable {
    case moon, circles, weather, battery, gauge, lab, arrows, tools

    var id: String { rawValue }

    var name: String {
        switch self {
        case .moon: "Moon phases"
        case .circles: "Circles"
        case .weather: "Weather"
        case .battery: "Battery"
        case .gauge: "Gauge"
        case .lab: "Lab"
        case .arrows: "Arrows"
        case .tools: "Tools"
        }
    }

    /// One symbol per column: To Do, Started, Doing, Finished, Killed.
    var symbols: [String] {
        switch self {
        case .moon:
            ["moonphase.new.moon", "moonphase.waxing.crescent", "moonphase.waxing.gibbous",
             "moonphase.full.moon", "moon.zzz"]
        case .circles:
            ["circle.dotted", "circle", "circle.lefthalf.filled", "checkmark.circle.fill", "xmark.circle"]
        case .weather:
            ["cloud.fog", "cloud.sun", "sun.min", "sun.max", "cloud.bolt.rain"]
        case .battery:
            ["battery.0percent", "battery.25percent", "battery.75percent", "battery.100percent", "bolt.slash"]
        case .gauge:
            ["gauge.with.dots.needle.0percent", "gauge.with.dots.needle.33percent",
             "gauge.with.dots.needle.67percent", "gauge.with.dots.needle.100percent", "xmark.octagon"]
        case .lab:
            ["list.clipboard", "testtube.2", "flask", "chart.line.uptrend.xyaxis", "xmark.bin"]
        case .arrows:
            ["tray", "play", "forward", "checkmark", "xmark"]
        case .tools:
            ["lightbulb", "pencil", "hammer", "trophy", "trash"]
        }
    }
}

/// The colours a project can have.
enum ProjectColor: String, Codable, CaseIterable, Identifiable {
    case red, orange, yellow, green, teal, blue, purple, pink, gray

    var id: String { rawValue }
    var name: String { rawValue.capitalized }

    var rgb: (r: Double, g: Double, b: Double) {
        switch self {
        case .red: (0.86, 0.27, 0.25)
        case .orange: (0.94, 0.55, 0.18)
        case .yellow: (0.93, 0.76, 0.16)
        case .green: (0.30, 0.66, 0.36)
        case .teal: (0.18, 0.64, 0.66)
        case .blue: (0.24, 0.48, 0.86)
        case .purple: (0.55, 0.38, 0.82)
        case .pink: (0.92, 0.45, 0.66)
        case .gray: (0.50, 0.50, 0.52)
        }
    }

    var color: Color { Color(red: rgb.r, green: rgb.g, blue: rgb.b) }

    /// Unknown colour names (say, from a newer version) fall back to gray instead of
    /// making the whole board unreadable.
    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = ProjectColor(rawValue: raw) ?? .gray
    }
}

/// A project that tasks can belong to.
struct Project: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var color: ProjectColor

    /// The capital letter shown in the project's badge.
    var initial: String {
        name.trimmingCharacters(in: .whitespaces).first.map { String($0).uppercased() } ?? "?"
    }
}

/// How a card shows which project it belongs to.
enum ProjectDisplay: String, CaseIterable, Identifiable {
    case dot, tint
    var id: String { rawValue }
    var name: String {
        switch self {
        case .dot: "Letter badges"
        case .tint: "Tinted card"
        }
    }
}

/// One task pinned to the board.
struct Card: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var notes: String = ""
    var status: CardStatus = .todo
    var createdAt = Date()
    /// When the card last arrived in Finished (nil if it isn't finished).
    var finishedAt: Date? = nil
    /// When the card last changed column (nil for cards made before this was tracked).
    var movedAt: Date? = nil
    /// The projects this card belongs to (none, one or several).
    var projectIDs: [UUID] = []

    /// Days the card has sat in its current column.
    var daysInColumn: Double {
        Date().timeIntervalSince(movedAt ?? createdAt) / 86_400
    }

    init(title: String, notes: String = "", status: CardStatus = .todo) {
        self.title = title
        self.notes = notes
        self.status = status
    }

    // Reading is lenient: missing fields get defaults, and boards saved when a card
    // could have only one project ("projectID") are converted to the list form.
    private enum CodingKeys: String, CodingKey {
        case id, title, notes, status, createdAt, finishedAt, movedAt, projectIDs
        case projectID   // older single-project format, read only
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        notes = try c.decodeIfPresent(String.self, forKey: .notes) ?? ""
        status = try c.decodeIfPresent(CardStatus.self, forKey: .status) ?? .todo
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        finishedAt = try c.decodeIfPresent(Date.self, forKey: .finishedAt)
        movedAt = try c.decodeIfPresent(Date.self, forKey: .movedAt)
        if let ids = try c.decodeIfPresent([UUID].self, forKey: .projectIDs) {
            projectIDs = ids
        } else if let single = try c.decodeIfPresent(UUID.self, forKey: .projectID) {
            projectIDs = [single]
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(title, forKey: .title)
        try c.encode(notes, forKey: .notes)
        try c.encode(status, forKey: .status)
        try c.encode(createdAt, forKey: .createdAt)
        try c.encodeIfPresent(finishedAt, forKey: .finishedAt)
        try c.encodeIfPresent(movedAt, forKey: .movedAt)
        try c.encode(projectIDs, forKey: .projectIDs)
    }
}

/// Everything saved in board.json.
struct BoardFile: Codable {
    var version: Int
    var projects: [Project]
    var cards: [Card]
}

/// What the editor sheet is currently editing.
enum EditorTarget: Identifiable, Equatable {
    /// A new card, starting in the given column.
    case new(CardStatus)
    case existing(UUID)

    var id: String {
        switch self {
        case .new: "new"
        case .existing(let id): id.uuidString
        }
    }
}
