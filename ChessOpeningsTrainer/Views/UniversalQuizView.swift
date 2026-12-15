import SwiftUI

// MARK: — Coordinator

struct UniversalQuizView: View {
    @EnvironmentObject private var appState: AppState
    @StateObject private var session = UniversalQuizSession()

    var body: some View {
        VStack(spacing: 0) {
            header

            DSBorder()

            if session.isComplete {
                completionPanel
            } else if let item = session.currentItem {
                Group {
                    switch item {
                    case .move(let opening):
                        MoveRecallItem(opening: opening) { correct in
                            appState.recordQuiz(for: opening, score: correct ? 1.0 : 0.0)
                            session.record(correct: correct)
                        }
                    case .concept(let q):
                        ConceptItem(question: q) { correct in
                            session.record(correct: correct)
                        }
                    }
                }
                .id(item.id)   // fresh state per item
            } else {
                Spacer()
            }
        }
        .background(Color.black)
        .toolbar(.hidden)
        .onAppear { session.startIfNeeded(openings: appState.openings) }
    }

    private var header: some View {
        HStack {
            Button { appState.navigationPath.removeLast() } label: {
                HStack(spacing: 4) {
                    Text("←").font(.mono(9)).foregroundStyle(DS.secondary)
                    Text("OPENINGS").font(.mono(9)).foregroundStyle(DS.secondary)
                }
            }
            .buttonStyle(.plain)
            Spacer()
            if !session.isComplete && session.total > 0 {
                Text("ITEM \(min(session.index + 1, session.total)) / \(session.total)")
                    .font(.mono(9)).foregroundStyle(DS.secondary)
                    .padding(.trailing, 16)
            }
            Text("UNIVERSAL QUIZ").font(.mono(9)).foregroundStyle(DS.gold)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
    }

    private var completionPanel: some View {
        VStack(spacing: 0) {
            Spacer()
            HStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { i in
                    Text("★")
                        .font(.system(size: 22))
                        .foregroundStyle(i < session.starRating ? DS.gold : DS.dim)
                }
            }
            .padding(.bottom, 16)

            Text("COMPLETE")
                .font(.display(24, weight: .light))
                .foregroundStyle(Color.white)
                .padding(.bottom, 8)

            Text("\(session.correctCount) / \(session.total)")
                .font(.mono(11))
                .foregroundStyle(DS.secondary)
                .padding(.bottom, 32)

            HStack(spacing: 32) {
                Button("TRY AGAIN") { session.restart() }
                    .font(.mono(10)).foregroundStyle(DS.secondary).buttonStyle(.plain)
                Button("GO HOME") { appState.navigationPath = [] }
                    .font(.mono(10)).foregroundStyle(DS.gold).buttonStyle(.plain)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: — Concept (multiple-choice) item

private struct ConceptItem: View {
    let question: ConceptQuestion
    let onAnswered: (Bool) -> Void

    @State private var picked: Int? = nil

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("CONCEPT")
                    .font(.mono(9)).foregroundStyle(DS.secondary)
                    .padding(.horizontal, 32).padding(.top, 32).padding(.bottom, 12)

                Text(question.prompt)
                    .font(.display(18, weight: .light))
                    .foregroundStyle(Color.white)
                    .lineSpacing(4)
                    .padding(.horizontal, 32)
                    .padding(.bottom, 28)

                ForEach(Array(question.options.enumerated()), id: \.offset) { idx, option in
                    Button { if picked == nil { picked = idx } } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Text(letter(idx))
                                .font(.mono(11))
                                .foregroundStyle(optionAccent(idx))
                                .frame(width: 16, alignment: .leading)
                            Text(option)
                                .font(.system(size: 13))
                                .foregroundStyle(optionTextColor(idx))
                                .lineSpacing(5)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.horizontal, 32)
                        .padding(.vertical, 14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(picked != nil)

                    DSBorder()
                }

                if picked != nil {
                    Button("NEXT →") { onAnswered(picked == question.answerIndex) }
                        .font(.mono(10))
                        .foregroundStyle(DS.gold)
                        .buttonStyle(.plain)
                        .padding(.horizontal, 32)
                        .padding(.vertical, 24)
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func letter(_ i: Int) -> String { ["A", "B", "C", "D"][safe: i] ?? "\(i)" }

    private func optionAccent(_ idx: Int) -> Color {
        guard let picked else { return DS.secondary }
        if idx == question.answerIndex { return .green }
        if idx == picked { return .red }
        return DS.dim
    }

    private func optionTextColor(_ idx: Int) -> Color {
        guard let picked else { return DS.bodyText }
        if idx == question.answerIndex { return Color.white }
        if idx == picked { return DS.secondary }
        return DS.dim
    }
}

// MARK: — Move-recall item (play opening from memory)

private struct MoveRecallItem: View {
    let opening: Opening
    let onComplete: (Bool) -> Void

    @EnvironmentObject private var appState: AppState
    @StateObject private var session: QuizSession

    @State private var selectedSquare: Square? = nil
    @State private var lastMove: ChessMove? = nil
    @State private var flashSquares: [String: Color] = [:]
    @State private var boardFlashRed = false
    @State private var manualFlip = false

    init(opening: Opening, onComplete: @escaping (Bool) -> Void) {
        self.opening = opening
        self.onComplete = onComplete
        _session = StateObject(wrappedValue: QuizSession(opening: opening))
    }

    private var boardPerspective: PieceColor {
        let base: PieceColor = appState.autoFlip ? opening.playerColor : .white
        return manualFlip ? base.opposite : base
    }

    var body: some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                boardSide(geo: geo).frame(width: geo.size.width * 0.55)
                DSBorder(axis: .vertical)
                infoSide.frame(width: geo.size.width * 0.45)
            }
        }
        .onAppear { Task { await session.playOpponentMoveIfNeeded() } }
    }

    private func boardSide(geo: GeometryProxy) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text(opening.name.uppercased())
                    .font(.mono(9)).foregroundStyle(DS.secondary)
                Spacer()
                FlipButton(isOn: $manualFlip)
            }
            .padding(.horizontal, 24).padding(.vertical, 14)

            DSBorder()
            Spacer()

            let boardSize = min(geo.size.width * 0.55 - 48, geo.size.height * 0.62)
            ZStack {
                BoardView(
                    board: session.board,
                    perspective: boardPerspective,
                    selectedSquare: selectedSquare,
                    legalTargets: [],
                    lastMove: lastMove,
                    flashSquares: flashSquares,
                    showCoordinates: appState.showCoordinates,
                    onSquareTapped: handleSquareTap,
                    onDrop: handleDrop
                )
                .frame(width: boardSize, height: boardSize)

                if boardFlashRed {
                    Rectangle().stroke(Color.red, lineWidth: 1)
                        .frame(width: boardSize, height: boardSize)
                        .allowsHitTesting(false)
                }
            }
            Spacer()
        }
    }

    private var infoSide: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("PLAY FROM MEMORY").font(.mono(9)).foregroundStyle(DS.secondary)
                Spacer()
            }
            .padding(.horizontal, 32).padding(.vertical, 14)

            DSBorder()

            if !opening.variation.isEmpty {
                Text(opening.variation)
                    .font(.system(size: 13)).foregroundStyle(DS.bodyText)
                    .padding(.horizontal, 32).padding(.vertical, 20)
                DSBorder()
            }

            Text("Play the opening's moves.\nNo hints shown.")
                .font(.system(size: 12)).foregroundStyle(DS.bodyText).lineSpacing(6)
                .padding(.horizontal, 32).padding(.vertical, 24)

            Spacer()
            DSBorder()
            Button("SKIP") { session.skipMove(); afterMove(correctFlash: nil) }
                .font(.mono(9)).foregroundStyle(DS.secondary).buttonStyle(.plain)
                .padding(.horizontal, 32).padding(.vertical, 14)
        }
    }

    // MARK: Interaction

    private func handleSquareTap(_ square: Square) {
        guard !session.isComplete else { return }
        if let from = selectedSquare {
            if let move = session.board.legalMoves().first(where: { $0.from == from && $0.to == square }) {
                submit(move)
            } else if let p = session.board[square], p.color == opening.playerColor {
                selectedSquare = square
            } else {
                selectedSquare = nil
            }
        } else if let p = session.board[square], p.color == opening.playerColor {
            selectedSquare = square
        }
    }

    private func handleDrop(from: Square, to: Square) {
        guard !session.isComplete else { return }
        if let move = session.board.legalMoves().first(where: { $0.from == from && $0.to == to }) {
            submit(move)
        }
    }

    private func submit(_ move: ChessMove) {
        selectedSquare = nil
        let san = session.board.san(for: move)
        lastMove = move
        session.submitMove(san)
        guard let attempt = session.lastAttempt else { return }

        if attempt.wasCorrect {
            flash(move.to.algebraic, color: .green, duration: 0.4)
            Task {
                await session.playOpponentMoveIfNeeded()
                finishIfComplete()
            }
        } else {
            flash(move.to.algebraic, color: .red, duration: 0.9)
            withAnimation(.linear(duration: 0.1)) { boardFlashRed = true }
            Task {
                try? await Task.sleep(for: .seconds(0.9))
                withAnimation(.linear(duration: 0.15)) { boardFlashRed = false }
                lastMove = nil
            }
        }
    }

    private func afterMove(correctFlash: Bool?) {
        Task {
            await session.playOpponentMoveIfNeeded()
            finishIfComplete()
        }
    }

    private func finishIfComplete() {
        if session.isComplete {
            // Brief pause so the final move is visible, then advance the universal quiz.
            Task {
                try? await Task.sleep(for: .seconds(0.5))
                onComplete(session.score == 1.0)
            }
        }
    }

    private func flash(_ alg: String, color: Color, duration: Double) {
        flashSquares[alg] = color
        Task {
            try? await Task.sleep(for: .seconds(duration))
            flashSquares.removeValue(forKey: alg)
        }
    }
}

// MARK: — Safe array index

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
