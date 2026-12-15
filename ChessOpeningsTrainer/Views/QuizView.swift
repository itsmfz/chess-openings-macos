import SwiftUI

struct QuizView: View {
    @StateObject private var session: QuizSession
    @EnvironmentObject private var appState: AppState

    @State private var selectedSquare: Square? = nil
    @State private var lastMove: ChessMove? = nil
    @State private var flashSquares: [String: Color] = [:]
    @State private var boardFlashRed = false
    @State private var didRecordResult = false
    @State private var manualFlip = false

    init(opening: Opening) {
        _session = StateObject(wrappedValue: QuizSession(opening: opening))
    }

    private var boardPerspective: PieceColor {
        let base: PieceColor = appState.autoFlip ? session.opening.playerColor : .white
        return manualFlip ? base.opposite : base
    }

    var body: some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                boardSide(geo: geo)
                    .frame(width: geo.size.width * 0.55)
                DSBorder(axis: .vertical)
                statusPanel
                    .frame(width: geo.size.width * 0.45)
            }
        }
        .background(Color.black)
        .toolbar(.hidden)
        .onAppear {
            Task { await session.playOpponentMoveIfNeeded() }
        }
        .onChange(of: session.isComplete) { complete in
            guard complete, !didRecordResult else { return }
            didRecordResult = true
            appState.recordQuiz(for: session.opening, score: session.score)
        }
    }

    // MARK: Board Side

    private func boardSide(geo: GeometryProxy) -> some View {
        VStack(spacing: 0) {
            HStack {
                Button { appState.navigationPath.removeLast() } label: {
                    HStack(spacing: 4) {
                        Text("←").font(.mono(9)).foregroundStyle(DS.secondary)
                        Text("OPENINGS").font(.mono(9)).foregroundStyle(DS.secondary)
                    }
                }
                .buttonStyle(.plain)
                Spacer()
                FlipButton(isOn: $manualFlip)
                Text("QUIZ").font(.mono(9)).foregroundStyle(DS.secondary)
                    .padding(.leading, 16)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 14)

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
                    Rectangle()
                        .stroke(Color.red, lineWidth: 1)
                        .frame(width: boardSize, height: boardSize)
                        .allowsHitTesting(false)
                }
            }

            progressDots
                .padding(.top, 16)

            Spacer()
        }
    }

    private var progressDots: some View {
        let playerMoves = session.opening.moves.enumerated().filter {
            $0.element.pieceColor == session.opening.playerColor
        }
        return HStack(spacing: 5) {
            ForEach(Array(playerMoves), id: \.offset) { idx, _ in
                let attempt = session.attempts.first(where: { $0.moveIndex == idx })
                Circle()
                    .fill(dotColor(attempt: attempt, idx: idx))
                    .frame(width: 5, height: 5)
            }
        }
    }

    private func dotColor(attempt: MoveAttempt?, idx: Int) -> Color {
        if let a = attempt { return a.wasCorrect ? DS.gold : Color(white: 0.25) }
        if idx == session.currentMoveIndex { return DS.secondary }
        return DS.dim
    }

    // MARK: Board Interaction

    private func handleSquareTap(_ square: Square) {
        guard !session.isComplete else { return }
        if let from = selectedSquare {
            let legal = session.board.legalMoves().filter { $0.from == from && $0.to == square }
            if let move = legal.first {
                submitMove(move)
            } else if let p = session.board[square], p.color == session.opening.playerColor {
                selectedSquare = square
            } else {
                selectedSquare = nil
            }
        } else {
            guard let p = session.board[square], p.color == session.opening.playerColor else { return }
            selectedSquare = square
        }
    }

    private func handleDrop(from: Square, to: Square) {
        guard !session.isComplete else { return }
        if let move = session.board.legalMoves().first(where: { $0.from == from && $0.to == to }) {
            submitMove(move)
        }
    }

    private func submitMove(_ move: ChessMove) {
        selectedSquare = nil
        let san = session.board.san(for: move)
        lastMove = move
        session.submitMove(san)

        guard let attempt = session.lastAttempt else { return }

        if attempt.wasCorrect {
            flash(move.to.algebraic, color: .green, duration: 0.45)
            Task { await session.playOpponentMoveIfNeeded() }
        } else {
            flash(move.to.algebraic, color: .red, duration: 1.0)
            withAnimation(.linear(duration: 0.1)) { boardFlashRed = true }
            Task {
                try? await Task.sleep(for: .seconds(1.0))
                withAnimation(.linear(duration: 0.15)) { boardFlashRed = false }
                lastMove = nil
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

    // MARK: Status Panel

    private var statusPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("QUIZ MODE").font(.mono(9)).foregroundStyle(DS.secondary)
                Spacer()
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 14)

            DSBorder()

            if session.isComplete {
                completionPanel
            } else {
                activeQuizPanel
            }
        }
        .background(Color.black)
    }

    private var activeQuizPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Move counter
            Text("PLAYER MOVE \(min(session.correctCount + session.attempts.filter { !$0.wasCorrect }.count + 1, session.totalPlayerMoves)) OF \(session.totalPlayerMoves)")
                .font(.mono(9))
                .foregroundStyle(DS.secondary)
                .padding(.horizontal, 32)
                .padding(.top, 24)
                .padding(.bottom, 20)

            DSBorder()

            Text("Play moves from memory.\nNo hints shown.")
                .font(.system(size: 12))
                .foregroundStyle(DS.bodyText)
                .lineSpacing(6)
                .padding(.horizontal, 32)
                .padding(.vertical, 24)

            Spacer()

            DSBorder()

            Button("SKIP") { session.skipMove() }
                .font(.mono(9))
                .foregroundStyle(DS.secondary)
                .buttonStyle(.plain)
                .disabled(session.isComplete)
                .padding(.horizontal, 32)
                .padding(.vertical, 14)
        }
    }

    private var completionPanel: some View {
        ScrollView {
            VStack(alignment: .center, spacing: 0) {
                // Stars
                HStack(spacing: 8) {
                    ForEach(0..<3, id: \.self) { i in
                        Text("★")
                            .font(.system(size: 22))
                            .foregroundStyle(i < session.starRating ? DS.gold : DS.dim)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 40)
                .padding(.bottom, 16)

                Text("COMPLETE")
                    .font(.display(24, weight: .light))
                    .foregroundStyle(Color.white)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.bottom, 8)

                Text("\(session.correctCount) / \(session.totalPlayerMoves)")
                    .font(.mono(11))
                    .foregroundStyle(DS.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.bottom, 32)

                HStack(spacing: 32) {
                    Button("TRY AGAIN") {
                        didRecordResult = false
                        lastMove = nil
                        flashSquares = [:]
                        session.restart()
                        Task { await session.playOpponentMoveIfNeeded() }
                    }
                    .font(.mono(10))
                    .foregroundStyle(DS.secondary)
                    .buttonStyle(.plain)

                    Button("GO HOME") {
                        appState.navigationPath = []
                    }
                    .font(.mono(10))
                    .foregroundStyle(DS.gold)
                    .buttonStyle(.plain)
                }
                .padding(.bottom, 40)

                // Missed moves
                let missed = session.attempts.filter { !$0.wasCorrect }
                if !missed.isEmpty {
                    DSBorder()
                        .padding(.bottom, 20)

                    VStack(alignment: .leading, spacing: 0) {
                        Text("MISSED")
                            .font(.mono(9))
                            .foregroundStyle(DS.secondary)
                            .padding(.horizontal, 32)
                            .padding(.bottom, 12)

                        ForEach(missed) { attempt in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Text("Move \(attempt.moveIndex + 1):")
                                        .font(.mono(9))
                                        .foregroundStyle(DS.secondary)
                                    Text(attempt.expectedSAN)
                                        .font(.mono(11))
                                        .foregroundStyle(DS.gold)
                                    if let played = attempt.playedSAN {
                                        Text("played \(played)")
                                            .font(.mono(9))
                                            .foregroundStyle(DS.secondary)
                                    }
                                }
                                Text(attempt.fcoExplanation)
                                    .font(.system(size: 11))
                                    .foregroundStyle(DS.bodyText)
                                    .lineSpacing(4)
                            }
                            .padding(.horizontal, 32)
                            .padding(.vertical, 10)

                            DSBorder()
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .scrollIndicators(.hidden)
    }
}
