import Foundation

enum QuizFeedbackMode: String, Codable {
    case immediate
    case endReview
}

struct MoveAttempt: Identifiable {
    let id = UUID()
    let moveIndex: Int
    let expectedSAN: String
    let playedSAN: String?
    let wasCorrect: Bool
    let fcoExplanation: String
}

@MainActor
final class QuizSession: ObservableObject {
    let opening: Opening
    let feedbackMode: QuizFeedbackMode

    @Published private(set) var currentMoveIndex: Int = 0
    @Published private(set) var attempts: [MoveAttempt] = []
    @Published private(set) var isComplete: Bool = false
    @Published private(set) var lastAttempt: MoveAttempt?
    @Published var board: ChessBoard

    private let startingFEN: String

    init(opening: Opening, feedbackMode: QuizFeedbackMode = .immediate) {
        self.opening = opening
        self.feedbackMode = feedbackMode
        self.startingFEN = ChessBoard.startingFEN
        self.board = ChessBoard.starting()
    }

    var currentMove: OpeningMove? {
        guard currentMoveIndex < opening.moves.count else { return nil }
        return opening.moves[currentMoveIndex]
    }

    var expectedSAN: String? { currentMove?.san }

    var score: Double {
        guard !attempts.isEmpty else { return 0 }
        // Score based on first attempt per player move only
        let playerMoveIndices = Set(
            opening.moves.enumerated()
                .filter { $0.element.pieceColor == opening.playerColor }
                .map { $0.offset }
        )
        let firstAttempts = playerMoveIndices.compactMap { idx in
            attempts.first(where: { $0.moveIndex == idx })
        }
        guard !firstAttempts.isEmpty else { return 0 }
        return Double(firstAttempts.filter { $0.wasCorrect }.count) / Double(firstAttempts.count)
    }

    var correctCount: Int {
        let playerMoveIndices = Set(
            opening.moves.enumerated()
                .filter { $0.element.pieceColor == opening.playerColor }
                .map { $0.offset }
        )
        return playerMoveIndices.filter { idx in
            attempts.first(where: { $0.moveIndex == idx })?.wasCorrect == true
        }.count
    }

    var totalPlayerMoves: Int {
        opening.moves.filter { $0.pieceColor == opening.playerColor }.count
    }

    var totalMoves: Int { opening.moves.count }

    var starRating: Int {
        switch score {
        case 1.0:     3
        case 0.70...: 2
        case 0.01...: 1
        default:      0
        }
    }

    // MARK: Submit (player move)

    func submitMove(_ san: String) {
        guard let expected = expectedSAN, !isComplete else { return }
        let correct = san == expected
        let alreadyAttempted = attempts.contains(where: { $0.moveIndex == currentMoveIndex })

        let attempt = MoveAttempt(
            moveIndex: currentMoveIndex,
            expectedSAN: expected,
            playedSAN: san,
            wasCorrect: correct,
            fcoExplanation: currentMove?.fcoExplanation ?? ""
        )
        // Only append first attempt per move index for scoring; always record for UI
        if !alreadyAttempted { attempts.append(attempt) }
        lastAttempt = attempt

        if correct {
            if let move = board.move(fromSAN: san) {
                board.applyMove(move)
            }
            currentMoveIndex += 1
            if currentMoveIndex >= opening.moves.count {
                isComplete = true
            }
        }
    }

    // MARK: Auto-play opponent moves

    func playOpponentMoveIfNeeded() async {
        while !isComplete,
              let move = currentMove,
              move.pieceColor != opening.playerColor {
            try? await Task.sleep(for: .seconds(0.55))
            if let m = board.move(fromSAN: move.san) {
                board.applyMove(m)
            } else if let fen = move.fen, let b = ChessBoard(fen: fen) {
                board = b
            }
            currentMoveIndex += 1
            if currentMoveIndex >= opening.moves.count {
                isComplete = true
            }
        }
    }

    // MARK: Skip

    func skipMove() {
        guard let expected = expectedSAN, !isComplete else { return }
        let alreadyAttempted = attempts.contains(where: { $0.moveIndex == currentMoveIndex })
        let attempt = MoveAttempt(
            moveIndex: currentMoveIndex,
            expectedSAN: expected,
            playedSAN: nil,
            wasCorrect: false,
            fcoExplanation: currentMove?.fcoExplanation ?? ""
        )
        if !alreadyAttempted { attempts.append(attempt) }
        lastAttempt = attempt

        if let move = board.move(fromSAN: expected) {
            board.applyMove(move)
        }
        currentMoveIndex += 1
        if currentMoveIndex >= opening.moves.count { isComplete = true }
    }

    // MARK: Restart

    func restart() {
        currentMoveIndex = 0
        attempts = []
        isComplete = false
        lastAttempt = nil
        board = ChessBoard.starting()
    }
}
