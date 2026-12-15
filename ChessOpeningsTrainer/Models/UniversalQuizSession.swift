import Foundation

// MARK: - Items

struct ConceptQuestion: Identifiable {
    let id = UUID()
    let prompt: String
    let opening: Opening
    let options: [String]
    let answerIndex: Int
}

enum UQItem: Identifiable {
    case move(Opening)
    case concept(ConceptQuestion)

    var id: String {
        switch self {
        case .move(let o):    return "move-\(o.id)"
        case .concept(let q): return "concept-\(q.id.uuidString)"
        }
    }
}

// MARK: - Session

@MainActor
final class UniversalQuizSession: ObservableObject {
    @Published private(set) var items: [UQItem] = []
    @Published private(set) var index: Int = 0
    @Published private(set) var results: [Bool] = []      // one per completed item
    @Published private(set) var isComplete: Bool = false

    private(set) var allOpenings: [Opening] = []
    private var length: Int = 10
    private var started = false

    init() {}

    /// Build the item list once openings are available (called from the view's onAppear).
    func startIfNeeded(openings: [Opening], length: Int = 10) {
        guard !started else { return }
        started = true
        self.allOpenings = openings
        self.length = length
        self.items = Self.buildItems(from: openings, length: length)
        if items.isEmpty { isComplete = true }
    }

    var currentItem: UQItem? {
        guard index < items.count else { return nil }
        return items[index]
    }

    var total: Int { items.count }
    var correctCount: Int { results.filter { $0 }.count }

    var score: Double {
        results.isEmpty ? 0 : Double(correctCount) / Double(results.count)
    }

    var starRating: Int {
        switch score {
        case 1.0:     return 3
        case 0.70...: return 2
        case 0.01...: return 1
        default:      return 0
        }
    }

    func record(correct: Bool) {
        guard !isComplete, index < items.count else { return }
        results.append(correct)
        index += 1
        if index >= items.count { isComplete = true }
    }

    func restart() {
        items = Self.buildItems(from: allOpenings, length: length)
        index = 0
        results = []
        isComplete = items.isEmpty
    }

    // MARK: Item generation

    private static func buildItems(from openings: [Opening], length: Int) -> [UQItem] {
        guard !openings.isEmpty else { return [] }
        let n = min(length, openings.count)
        let picks = Array(openings.shuffled().prefix(n))

        return picks.map { opening in
            // ~50/50 move vs concept; fall back to move if concept can't be built
            if Bool.random(), let q = makeConcept(for: opening, pool: openings) {
                return .concept(q)
            }
            return .move(opening)
        }
    }

    private static func makeConcept(for opening: Opening, pool: [Opening]) -> ConceptQuestion? {
        enum Field { case keyIdea, commonMistake, theme }
        let candidates: [Field] = [
            opening.keyIdea.isEmpty ? nil : .keyIdea,
            opening.commonMistake.isEmpty ? nil : .commonMistake,
            opening.strategicThemes.isEmpty ? nil : .theme
        ].compactMap { $0 }
        guard let field = candidates.randomElement() else { return nil }

        let prompt: String
        let correct: String
        var distractors: [String]

        switch field {
        case .keyIdea:
            prompt = "What is the key idea of \(opening.displayTitle)?"
            correct = opening.keyIdea
            distractors = pool.filter { $0.id != opening.id && !$0.keyIdea.isEmpty }.map { $0.keyIdea }
        case .commonMistake:
            prompt = "What is a common mistake in \(opening.displayTitle)?"
            correct = opening.commonMistake
            distractors = pool.filter { $0.id != opening.id && !$0.commonMistake.isEmpty }.map { $0.commonMistake }
        case .theme:
            prompt = "Which is a key strategic theme of \(opening.displayTitle)?"
            correct = opening.strategicThemes.randomElement()!
            let own = Set(opening.strategicThemes)
            distractors = pool
                .filter { $0.id != opening.id }
                .flatMap { $0.strategicThemes }
                .filter { !own.contains($0) }
        }

        // Unique distractors, exclude correct, take 3
        var seen = Set<String>([correct])
        let chosen = distractors.shuffled().filter { seen.insert($0).inserted }.prefix(3)
        guard chosen.count == 3 else { return nil }

        var options = ([correct] + chosen).shuffled()
        let answerIndex = options.firstIndex(of: correct) ?? 0
        return ConceptQuestion(prompt: prompt, opening: opening, options: options, answerIndex: answerIndex)
    }
}
