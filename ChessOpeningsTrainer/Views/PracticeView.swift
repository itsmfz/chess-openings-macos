import SwiftUI

// MARK: — State

enum PracticeState: Equatable {
    case waitingForMove
    case correctMove(san: String, explanation: String)
    case wrongMove(played: String, expected: String, explanation: String)
    case showingConsequence(line: [String], explanation: String)
    case complete
}

// MARK: — ViewModel

@MainActor
final class PracticeViewModel: ObservableObject {
    let opening: Opening

    @Published var board: ChessBoard = ChessBoard.starting()
    @Published var currentMoveIndex: Int = 0
    @Published var state: PracticeState = .waitingForMove
    @Published var selectedSquare: Square? = nil
    @Published var legalTargets: [Square] = []
    @Published var lastMove: ChessMove? = nil
    @Published var flashSquares: [String: Color] = [:]
    @Published var correctCount: Int = 0
    @Published var totalAttempts: Int = 0

    init(opening: Opening) { self.opening = opening }

    var currentExpected: OpeningMove? {
        guard currentMoveIndex < opening.moves.count else { return nil }
        return opening.moves[currentMoveIndex]
    }

    var isPlayerTurn: Bool {
        currentExpected?.pieceColor == opening.playerColor
    }

    var progressFraction: Double {
        opening.moves.isEmpty ? 1 : Double(currentMoveIndex) / Double(opening.moves.count)
    }

    var totalPlayerMoves: Int {
        opening.moves.filter { $0.pieceColor == opening.playerColor }.count
    }

    func selectSquare(_ square: Square) {
        guard case .waitingForMove = state, isPlayerTurn else { return }
        if let from = selectedSquare {
            let moves = board.legalMoves().filter { $0.from == from && $0.to == square }
            if let move = moves.first {
                attemptMove(move)
            } else if let p = board[square], p.color == opening.playerColor {
                selectedSquare = square
                legalTargets = board.legalMoves().filter { $0.from == square }.map { $0.to }
            } else {
                selectedSquare = nil; legalTargets = []
            }
        } else {
            guard let p = board[square], p.color == opening.playerColor else { return }
            selectedSquare = square
            legalTargets = board.legalMoves().filter { $0.from == square }.map { $0.to }
        }
    }

    func handleDrop(from: Square, to: Square) {
        guard case .waitingForMove = state, isPlayerTurn else { return }
        if let move = board.legalMoves().first(where: { $0.from == from && $0.to == to }) {
            attemptMove(move)
        }
    }

    private func attemptMove(_ move: ChessMove) {
        selectedSquare = nil; legalTargets = []
        guard let expected = currentExpected else { return }
        let playedSAN = board.san(for: move)
        totalAttempts += 1

        if playedSAN == expected.san {
            board.applyMove(move)
            lastMove = move
            correctCount += 1
            currentMoveIndex += 1
            flashSquare(move.to.algebraic, color: .green, duration: 0.3)
            state = .correctMove(san: playedSAN, explanation: expected.fcoExplanation)

            if currentMoveIndex < opening.moves.count {
                let next = opening.moves[currentMoveIndex]
                if next.pieceColor != opening.playerColor {
                    Task {
                        try? await Task.sleep(for: .seconds(0.8))
                        await playOpponentMove(next)
                    }
                }
            } else {
                Task {
                    try? await Task.sleep(for: .seconds(0.6))
                    state = .complete
                }
            }
        } else {
            // Wrong: board border flash only, no destination square flash
            state = .wrongMove(
                played: playedSAN,
                expected: expected.san,
                explanation: expected.consequence?.wrongMoveExplanation ?? expected.fcoExplanation
            )
            Task {
                try? await Task.sleep(for: .seconds(1.5))
                retryMove()
            }
        }
    }

    private func flashSquare(_ alg: String, color: Color, duration: Double) {
        flashSquares[alg] = color
        Task {
            try? await Task.sleep(for: .seconds(duration))
            flashSquares.removeValue(forKey: alg)
        }
    }

    func playOpponentMove(_ opMove: OpeningMove) async {
        if let m = board.move(fromSAN: opMove.san) {
            lastMove = m
            board.applyMove(m)
        } else if let fen = opMove.fen, let b = ChessBoard(fen: fen) {
            board = b
        }
        currentMoveIndex += 1
        state = currentMoveIndex >= opening.moves.count ? .complete : .waitingForMove
    }

    func retryMove() {
        flashSquares = [:]
        state = .waitingForMove
    }

    func skipToNext() {
        guard let expected = currentExpected else { return }
        if let m = board.move(fromSAN: expected.san) {
            board.applyMove(m); lastMove = m
        } else if let fen = expected.fen, let b = ChessBoard(fen: fen) {
            board = b
        }
        currentMoveIndex += 1
        flashSquares = [:]
        state = currentMoveIndex >= opening.moves.count ? .complete : .waitingForMove
    }

    func restart() {
        board = ChessBoard.starting()
        currentMoveIndex = 0
        state = .waitingForMove
        selectedSquare = nil
        legalTargets = []
        lastMove = nil
        flashSquares = [:]
        correctCount = 0
        totalAttempts = 0
    }
}

// MARK: — PracticeView

struct PracticeView: View {
    @StateObject private var vm: PracticeViewModel
    @EnvironmentObject private var appState: AppState
    @State private var boardFlashRed = false
    @State private var manualFlip = false
    @State private var didRecord = false

    init(opening: Opening) {
        _vm = StateObject(wrappedValue: PracticeViewModel(opening: opening))
    }

    var body: some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                boardSide(geo: geo)
                    .frame(width: geo.size.width * 0.55)
                DSBorder(axis: .vertical)
                coachingPanel
                    .frame(width: geo.size.width * 0.45)
            }
        }
        .background(Color.black)
        .toolbar(.hidden)
        .onAppear {
            if let first = vm.opening.moves.first, first.pieceColor != vm.opening.playerColor {
                Task {
                    try? await Task.sleep(for: .seconds(0.5))
                    await vm.playOpponentMove(first)
                }
            }
        }
        .onChange(of: vm.state) { newState in
            if case .wrongMove = newState {
                withAnimation(.linear(duration: 0.1)) { boardFlashRed = true }
                Task {
                    try? await Task.sleep(for: .seconds(1.0))
                    withAnimation(.linear(duration: 0.15)) { boardFlashRed = false }
                }
            }
            if case .complete = newState, !didRecord {
                didRecord = true
                appState.recordPractice(for: vm.opening, correct: vm.correctCount, total: vm.totalPlayerMoves)
            }
        }
    }

    private var boardPerspective: PieceColor {
        let base: PieceColor = appState.autoFlip ? vm.opening.playerColor : .white
        return manualFlip ? base.opposite : base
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
                Text("PRACTICE").font(.mono(9)).foregroundStyle(DS.secondary)
                    .padding(.leading, 16)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 14)

            DSBorder()

            Spacer()

            let boardSize = min(geo.size.width * 0.55 - 48, geo.size.height * 0.62)

            ZStack {
                BoardView(
                    board: vm.board,
                    perspective: boardPerspective,
                    selectedSquare: vm.selectedSquare,
                    legalTargets: vm.legalTargets,
                    lastMove: vm.lastMove,
                    arrows: [],
                    highlightSquares: [],
                    flashSquares: vm.flashSquares,
                    showCoordinates: appState.showCoordinates,
                    onSquareTapped: { vm.selectSquare($0) },
                    onDrop: { vm.handleDrop(from: $0, to: $1) }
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

    // One dot per move in movesExplained; gold = completed, dim = upcoming
    private var progressDots: some View {
        HStack(spacing: 5) {
            ForEach(Array(vm.opening.movesExplained.enumerated()), id: \.offset) { idx, _ in
                Circle()
                    .fill(idx < vm.currentMoveIndex ? DS.gold : DS.dim)
                    .frame(width: 5, height: 5)
            }
        }
    }

    // MARK: Coaching Panel

    private var coachingPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("PRACTICE MODE").font(.mono(9)).foregroundStyle(DS.secondary)
                Spacer()
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 14)

            DSBorder()

            if case .complete = vm.state {
                completionPanel
            } else {
                activeCoachingContent
            }
        }
        .background(Color.black)
    }

    private var activeCoachingContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if vm.isPlayerTurn {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("PLAY")
                            .font(.mono(9))
                            .foregroundStyle(DS.secondary)
                            .padding(.top, 4)
                        Text(vm.currentExpected?.san ?? "—")
                            .font(.display(20, weight: .light))
                            .foregroundStyle(DS.gold)
                    }
                    .padding(.horizontal, 32)
                    .padding(.top, 32)
                    .padding(.bottom, 24)
                } else {
                    Text("OPPONENT")
                        .font(.mono(9))
                        .foregroundStyle(DS.secondary)
                        .padding(.horizontal, 32)
                        .padding(.top, 32)
                        .padding(.bottom, 24)
                }

                DSBorder()

                Group {
                    switch vm.state {
                    case .correctMove(let san, let explanation):
                        VStack(alignment: .leading, spacing: 10) {
                            Text(san)
                                .font(.mono(13, weight: .medium))
                                .foregroundStyle(Color.white)
                            Text(explanation)
                                .font(.system(size: 12))
                                .foregroundStyle(DS.bodyText)
                                .lineSpacing(6)
                        }
                        .padding(.horizontal, 32)
                        .padding(.vertical, 24)
                        .transition(.opacity)

                    case .wrongMove(_, let expected, _):
                        HStack(spacing: 8) {
                            Text("BEST:").font(.mono(9)).foregroundStyle(DS.secondary)
                            Text(expected).font(.mono(13)).foregroundStyle(DS.gold)
                        }
                        .padding(.horizontal, 32)
                        .padding(.vertical, 24)
                        .transition(.opacity)

                    default:
                        EmptyView()
                    }
                }
                .animation(.easeIn(duration: 0.3), value: vm.state)
            }
        }
        .scrollIndicators(.hidden)
    }

    private var completionPanel: some View {
        VStack(alignment: .center, spacing: 0) {
            Spacer()

            Text("COMPLETE")
                .font(.display(24, weight: .light))
                .foregroundStyle(Color.white)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.bottom, 12)

            Text("\(vm.correctCount) / \(vm.totalPlayerMoves)")
                .font(.mono(11))
                .foregroundStyle(DS.secondary)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.bottom, 32)

            HStack(spacing: 32) {
                Button("TRY AGAIN") { didRecord = false; vm.restart() }
                    .font(.mono(10))
                    .foregroundStyle(DS.secondary)
                    .buttonStyle(.plain)

                Button("GO TO QUIZ") {
                    appState.navigationPath.removeLast()
                    appState.navigationPath.append(AppRoute.quiz(vm.opening))
                }
                .font(.mono(10))
                .foregroundStyle(DS.gold)
                .buttonStyle(.plain)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
