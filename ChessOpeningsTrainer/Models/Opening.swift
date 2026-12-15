import Foundation

// MARK: - Enums

enum OpeningFamily: String, Codable, CaseIterable, Identifiable {
    case d4 = "1d4"
    case e4 = "1e4"
    case flank = "flank"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .d4:    "1. d4 Openings"
        case .e4:    "1. e4 Openings"
        case .flank: "Flank Openings"
        }
    }

    var icon: String {
        switch self {
        case .d4:    "d"
        case .e4:    "e"
        case .flank: "f"
        }
    }
}

enum Difficulty: String, Codable, CaseIterable, Identifiable, Comparable {
    case beginner, intermediate, advanced
    var id: String { rawValue }
    var displayName: String { rawValue.capitalized }

    private var sortOrder: Int {
        switch self { case .beginner: 0; case .intermediate: 1; case .advanced: 2 }
    }

    static func < (lhs: Difficulty, rhs: Difficulty) -> Bool { lhs.sortOrder < rhs.sortOrder }
}

// MARK: - Data Models

struct BoardArrow: Codable, Identifiable, Equatable {
    var id: String { "\(from)-\(to)" }
    let from: String  // algebraic, e.g. "e4"
    let to: String
}

struct Consequence: Codable, Equatable {
    let commonWrongMoves: [String]
    let wrongMoveExplanation: String
    let punishingLine: [String]
    let punishingExplanation: String
}

struct OpeningMove: Codable, Identifiable, Equatable {
    let san: String
    let fen: String?                   // position AFTER this move (optional — not always in JSON)
    let side: String                   // "white" | "black"
    let fcoExplanation: String
    let arrows: [BoardArrow]
    let highlightSquares: [String]
    let consequence: Consequence?

    var id: String { "\(san)-\(fen ?? "")" }
    var pieceColor: PieceColor { side == "white" ? .white : .black }
}

struct Variation: Codable, Identifiable, Equatable {
    let name: String
    let moves: [MoveExplained]
    let keyIdea: String

    var id: String { name }

    enum CodingKeys: String, CodingKey {
        case name, moves
        case keyIdea = "key_idea"
    }
}

struct MoveExplained: Codable, Equatable {
    let san: String
    let side: String
    let explanation: String
}

struct Opening: Codable, Identifiable, Equatable, Hashable {
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    let id: String
    let name: String
    let variation: String
    let eco: String
    let family: OpeningFamily
    let colour: String                 // "white" | "black" | "both"
    let difficulty: Difficulty
    let fcoBriefing: String
    let moveSequence: [String]
    let movesExplained: [MoveExplained]
    let strategicThemes: [String]
    let keyIdea: String
    let commonMistake: String
    let resultingPosition: String
    let variations: [Variation]

    enum CodingKeys: String, CodingKey {
        case id, name, variation, eco, family, colour, difficulty, variations
        case fcoBriefing       = "fco_briefing"
        case moveSequence      = "move_sequence"
        case movesExplained    = "moves_explained"
        case strategicThemes   = "strategic_themes"
        case keyIdea           = "key_idea"
        case commonMistake     = "common_mistake"
        case resultingPosition = "resulting_position"
    }

    // Synthesise OpeningMove objects from movesExplained so existing views keep working
    var moves: [OpeningMove] {
        movesExplained.map { m in
            OpeningMove(
                san: m.san,
                fen: nil,
                side: m.side,
                fcoExplanation: m.explanation,
                arrows: [],
                highlightSquares: [],
                consequence: nil
            )
        }
    }

    var playerColor: PieceColor {
        colour == "black" ? .black : .white
    }

    var displayTitle: String {
        variation.isEmpty ? name : "\(name) — \(variation)"
    }
}

// MARK: - Progress

struct OpeningProgress: Codable, Identifiable {
    let id: String                     // matches Opening.id
    var masteryPercent: Double
    var timesStudied: Int
    var timesQuizzed: Int
    var lastStudied: Date?
    var quizScores: [Double]           // 0.0–1.0 per session
    var nextReviewDate: Date?

    var averageScore: Double {
        quizScores.isEmpty ? 0 : quizScores.reduce(0, +) / Double(quizScores.count)
    }

    var starRating: Int {
        switch masteryPercent {
        case 80...: 3
        case 50...: 2
        case 20...: 1
        default:    0
        }
    }

    init(id: String) {
        self.id = id
        masteryPercent = 0
        timesStudied = 0
        timesQuizzed = 0
        quizScores = []
    }
}
