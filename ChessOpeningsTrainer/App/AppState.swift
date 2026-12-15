import Foundation
import SwiftUI

enum AppRoute: Hashable {
    case home
    case learn(Opening)
    case practice(Opening)
    case quiz(Opening)
    case progress
    case universalQuiz

    static func == (lhs: AppRoute, rhs: AppRoute) -> Bool {
        switch (lhs, rhs) {
        case (.home, .home), (.progress, .progress), (.universalQuiz, .universalQuiz): true
        case let (.learn(a), .learn(b)): a.id == b.id
        case let (.practice(a), .practice(b)): a.id == b.id
        case let (.quiz(a), .quiz(b)): a.id == b.id
        default: false
        }
    }

    func hash(into hasher: inout Hasher) {
        switch self {
        case .home:           hasher.combine(0)
        case .progress:       hasher.combine(1)
        case .learn(let o):   hasher.combine(2); hasher.combine(o.id)
        case .practice(let o):hasher.combine(3); hasher.combine(o.id)
        case .quiz(let o):    hasher.combine(4); hasher.combine(o.id)
        case .universalQuiz:  hasher.combine(5)
        }
    }
}

@MainActor
final class AppState: ObservableObject {
    @Published private(set) var openings: [Opening] = []
    @Published var progress: [String: OpeningProgress] = [:]
    @Published var selectedFamily: OpeningFamily = .e4
    @Published var searchText: String = ""
    @Published var selectedDifficulty: Difficulty? = nil
    @Published var navigationPath: [AppRoute] = []

    // Board preferences (persisted)
    @Published var boardTheme: BoardTheme = .classic { didSet { savePrefs() } }
    @Published var showCoordinates: Bool = true       { didSet { savePrefs() } }
    @Published var autoFlip: Bool = true              { didSet { savePrefs() } }
    @Published var animationSpeed: Double = 0.15

    private let progressKey = "opening_progress"
    private let prefsKeyTheme = "pref_board_theme"
    private let prefsKeyCoords = "pref_show_coordinates"
    private let prefsKeyAutoFlip = "pref_auto_flip"

    private var prefsLoaded = false

    init() {
        loadOpenings()
        loadProgress()
        loadPrefs()
    }

    // MARK: Openings

    private func loadOpenings() {
        guard let url = Bundle.main.url(forResource: "openings", withExtension: "json") else {
            print("❌ openings.json not found in bundle")
            openings = Opening.sampleData
            return
        }
        print("✅ Found openings.json at: \(url)")
        do {
            let data = try Data(contentsOf: url)
            print("✅ Data loaded: \(data.count) bytes")
            let decoded = try JSONDecoder().decode([Opening].self, from: data)
            print("✅ Decoded \(decoded.count) openings")
            openings = decoded
        } catch {
            print("❌ Decode error: \(error)")
            openings = Opening.sampleData
        }
    }

    var filteredOpenings: [Opening] {
        openings.filter { o in
            o.family == selectedFamily &&
            (searchText.isEmpty || o.name.localizedCaseInsensitiveContains(searchText) || o.variation.localizedCaseInsensitiveContains(searchText)) &&
            (selectedDifficulty == nil || o.difficulty == selectedDifficulty)
        }
    }

    func openingsForFamily(_ family: OpeningFamily) -> [Opening] {
        openings.filter { $0.family == family }
    }

    // MARK: Progress

    private func loadProgress() {
        guard let data = UserDefaults.standard.data(forKey: progressKey),
              let decoded = try? JSONDecoder().decode([String: OpeningProgress].self, from: data) else { return }
        progress = decoded
    }

    func saveProgress() {
        guard let data = try? JSONEncoder().encode(progress) else { return }
        UserDefaults.standard.set(data, forKey: progressKey)
    }

    func progressFor(_ opening: Opening) -> OpeningProgress {
        progress[opening.id] ?? OpeningProgress(id: opening.id)
    }

    func recordStudy(for opening: Opening) {
        var p = progressFor(opening)
        p.recordStudySession()
        progress[opening.id] = p
        saveProgress()
    }

    func recordQuiz(for opening: Opening, score: Double) {
        var p = progressFor(opening)
        p.recordQuizResult(score: score)
        progress[opening.id] = p
        saveProgress()
    }

    func recordPractice(for opening: Opening, correct: Int, total: Int) {
        var p = progressFor(opening)
        p.recordPracticeSession(correct: correct, total: total)
        progress[opening.id] = p
        saveProgress()
    }

    // MARK: Preferences

    private func loadPrefs() {
        let d = UserDefaults.standard
        if let raw = d.string(forKey: prefsKeyTheme), let t = BoardTheme(rawValue: raw) {
            boardTheme = t
        }
        if d.object(forKey: prefsKeyCoords) != nil {
            showCoordinates = d.bool(forKey: prefsKeyCoords)
        }
        if d.object(forKey: prefsKeyAutoFlip) != nil {
            autoFlip = d.bool(forKey: prefsKeyAutoFlip)
        }
        prefsLoaded = true
    }

    private func savePrefs() {
        guard prefsLoaded else { return }   // don't write while loading
        let d = UserDefaults.standard
        d.set(boardTheme.rawValue, forKey: prefsKeyTheme)
        d.set(showCoordinates, forKey: prefsKeyCoords)
        d.set(autoFlip, forKey: prefsKeyAutoFlip)
    }

    // MARK: Grouping

    /// Openings grouped by name, ordered by family then name. Used by the sidebar.
    var groupedOpenings: [(name: String, items: [Opening])] {
        let grouped = Dictionary(grouping: openings, by: { $0.name })
        return grouped
            .map { (name: $0.key, items: $0.value) }
            .sorted { lhs, rhs in
                let lf = lhs.items.first?.family.rawValue ?? ""
                let rf = rhs.items.first?.family.rawValue ?? ""
                if lf != rf { return lf < rf }
                return lhs.name < rhs.name
            }
    }

    // MARK: Stats

    var totalMovesMastered: Int {
        openings.reduce(0) { acc, o in
            let p = progressFor(o)
            return acc + Int(Double(o.moveSequence.count) * p.masteryPercent / 100.0)
        }
    }

    var openingsMastered: Int {
        openings.filter { progressFor($0).masteryPercent >= 80 }.count
    }

    var dueForReview: [Opening] {
        openings.filter { progressFor($0).isDueForReview && progressFor($0).timesQuizzed > 0 }
    }
}

// MARK: - Board Theme

enum BoardTheme: String, CaseIterable, Identifiable {
    case classic, minimal, dark
    var id: String { rawValue }

    var lightColor: Color {
        switch self {
        case .classic: Color(red: 0.94, green: 0.85, blue: 0.71)
        case .minimal: Color(white: 0.9)
        case .dark:    Color(red: 0.46, green: 0.59, blue: 0.34)
        }
    }

    var darkColor: Color {
        switch self {
        case .classic: Color(red: 0.71, green: 0.53, blue: 0.39)
        case .minimal: Color(white: 0.55)
        case .dark:    Color(red: 0.18, green: 0.31, blue: 0.09)
        }
    }
}
