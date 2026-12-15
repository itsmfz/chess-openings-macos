import SwiftUI
import AVFoundation

// MARK: — ViewModel (logic unchanged)

@MainActor
final class LearnViewModel: ObservableObject {
    let opening: Opening
    @Published var currentIndex: Int = -1
    @Published var board: ChessBoard = ChessBoard.starting()
    @Published var isAutoPlaying: Bool = false
    @Published var showAnnotation: Bool = false

    private var autoPlayTask: Task<Void, Never>?
    private let synthesizer = AVSpeechSynthesizer()

    init(opening: Opening) { self.opening = opening }

    var currentMove: MoveExplained? {
        guard currentIndex >= 0, currentIndex < opening.movesExplained.count else { return nil }
        return opening.movesExplained[currentIndex]
    }

    var canGoBack: Bool    { currentIndex >= 0 }
    var canGoForward: Bool { currentIndex < opening.movesExplained.count - 1 }

    var moveCounter: String {
        let cur = currentIndex + 1
        let total = opening.movesExplained.count
        return String(format: "MOVE %02d / %02d", max(cur, 0), total)
    }

    var displayBriefing: String {
        currentIndex < 0 ? opening.fcoBriefing : (currentMove?.explanation ?? "")
    }

    private func replayBoard(upTo index: Int) -> ChessBoard {
        var b = ChessBoard.starting()
        for i in 0...index {
            let san = opening.movesExplained[i].san
            if let m = b.move(fromSAN: san) { b.applyMove(m) }
        }
        return b
    }

    func stepForward() {
        guard canGoForward else { return }
        let nextIdx = currentIndex + 1
        let san = opening.movesExplained[nextIdx].san
        if let m = board.move(fromSAN: san) {
            board.applyMove(m)
        } else {
            board = replayBoard(upTo: nextIdx)
        }
        currentIndex = nextIdx
        withAnimation(.easeInOut(duration: 0.15)) { showAnnotation = true }
    }

    func stepBack() {
        guard canGoBack else { return }
        currentIndex -= 1
        if currentIndex < 0 {
            board = ChessBoard.starting()
        } else {
            board = replayBoard(upTo: currentIndex)
        }
        withAnimation(.easeInOut(duration: 0.15)) { showAnnotation = currentIndex >= 0 }
    }

    func jumpTo(index: Int) {
        guard index >= 0, index < opening.movesExplained.count else { return }
        board = replayBoard(upTo: index)
        currentIndex = index
        showAnnotation = true
    }

    func startAutoPlay(speed: Double = 1.4) {
        guard !isAutoPlaying else { stopAutoPlay(); return }
        isAutoPlaying = true
        autoPlayTask = Task {
            while canGoForward && !Task.isCancelled {
                stepForward()
                try? await Task.sleep(for: .seconds(speed))
            }
            isAutoPlaying = false
        }
    }

    func stopAutoPlay() {
        autoPlayTask?.cancel()
        autoPlayTask = nil
        isAutoPlaying = false
    }

    func speakAnnotation() {
        guard let text = currentMove?.explanation else { return }
        let utterance = AVSpeechUtterance(string: text)
        utterance.rate = 0.48
        synthesizer.speak(utterance)
    }

    func stopSpeaking() { synthesizer.stopSpeaking(at: .immediate) }
}

// MARK: — LearnView

struct LearnView: View {
    @StateObject private var vm: LearnViewModel
    @EnvironmentObject private var appState: AppState
    @State private var manualFlip = false

    init(opening: Opening) {
        _vm = StateObject(wrappedValue: LearnViewModel(opening: opening))
    }

    private var boardPerspective: PieceColor {
        let base: PieceColor = appState.autoFlip ? vm.opening.playerColor : .white
        return manualFlip ? base.opposite : base
    }

    var body: some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                // Left 55%: board
                boardSide(geo: geo)
                    .frame(width: geo.size.width * 0.55)

                DSBorder(axis: .vertical)

                // Right 45%: annotation
                annotationPanel
                    .frame(width: geo.size.width * 0.45)
            }
        }
        .background(Color.black)
        .toolbar(.hidden)
        .onDisappear { vm.stopAutoPlay(); vm.stopSpeaking() }
        .onAppear { appState.recordStudy(for: vm.opening) }
    }

    // MARK: Board Side

    private func boardSide(geo: GeometryProxy) -> some View {
        VStack(spacing: 0) {
            // Back nav
            HStack {
                Button {
                    appState.navigationPath.removeLast()
                } label: {
                    HStack(spacing: 4) {
                        Text("←").font(.mono(9)).foregroundStyle(DS.secondary)
                        Text("OPENINGS").font(.mono(9)).foregroundStyle(DS.secondary)
                    }
                }
                .buttonStyle(.plain)
                Spacer()
                FlipButton(isOn: $manualFlip)
                Text("LEARN").font(.mono(9)).foregroundStyle(DS.secondary)
                    .padding(.leading, 16)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 14)

            DSBorder()

            Spacer()

            // Board constrained to ~55% of view height
            let boardSize = min(geo.size.width * 0.55 - 48, geo.size.height * 0.62)
            BoardView(
                board: vm.board,
                perspective: boardPerspective,
                arrows: [],
                highlightSquares: [],
                showCoordinates: appState.showCoordinates
            )
            .frame(width: boardSize, height: boardSize)

            Spacer()
        }
    }

    // MARK: Annotation Panel

    private var annotationPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Move counter header
            HStack {
                Text(vm.moveCounter)
                    .font(.mono(9))
                    .foregroundStyle(DS.secondary)
                Spacer()
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 14)

            DSBorder()

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // Large SAN
                    if let move = vm.currentMove {
                        Text(move.san)
                            .font(.display(28, weight: .light))
                            .foregroundStyle(Color.white)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 32)
                            .padding(.bottom, 4)

                        // Side label
                        Text(move.side.uppercased())
                            .font(.mono(9))
                            .foregroundStyle(DS.gold)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.bottom, 24)
                    } else {
                        Text(vm.opening.name)
                            .font(.display(20, weight: .light))
                            .foregroundStyle(Color.white)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 32)
                            .padding(.bottom, 24)
                    }

                    DSBorder()

                    // Explanation
                    Text(vm.displayBriefing)
                        .font(.system(size: 13))
                        .foregroundStyle(DS.bodyText)
                        .lineSpacing(8)
                        .padding(.horizontal, 32)
                        .padding(.vertical, 24)

                    // Themes (on opening overview)
                    if vm.currentIndex < 0 && !vm.opening.strategicThemes.isEmpty {
                        DSBorder()
                        Text(vm.opening.strategicThemes.joined(separator: ", "))
                            .font(.mono(9))
                            .foregroundStyle(DS.secondary)
                            .padding(.horizontal, 32)
                            .padding(.vertical, 16)
                    }

                    // Key idea on last move
                    if vm.currentIndex == vm.opening.movesExplained.count - 1 {
                        DSBorder()
                        VStack(alignment: .leading, spacing: 6) {
                            Text("KEY IDEA")
                                .font(.mono(9))
                                .foregroundStyle(DS.gold)
                            Text(vm.opening.keyIdea)
                                .font(.system(size: 12))
                                .foregroundStyle(DS.bodyText)
                                .lineSpacing(6)
                        }
                        .padding(.horizontal, 32)
                        .padding(.vertical, 16)
                    }
                }
            }
            .scrollIndicators(.hidden)

            Spacer(minLength: 0)

            DSBorder()

            // Navigation controls
            HStack(spacing: 0) {
                // Prev
                Button { vm.stepBack() } label: {
                    Text("←")
                        .font(.system(size: 14))
                        .foregroundStyle(vm.canGoBack ? DS.secondary : DS.dim)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.plain)
                .disabled(!vm.canGoBack)
                .keyboardShortcut(.leftArrow, modifiers: [])

                DSBorder(axis: .vertical).frame(height: 44)

                // Auto-play toggle
                Button { vm.startAutoPlay() } label: {
                    Text("AUTO")
                        .font(.mono(9))
                        .foregroundStyle(vm.isAutoPlaying ? DS.gold : DS.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.plain)

                DSBorder(axis: .vertical).frame(height: 44)

                // TTS
                Button { vm.speakAnnotation() } label: {
                    Image(systemName: "speaker.wave.2")
                        .font(.system(size: 11))
                        .foregroundStyle(DS.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.plain)

                DSBorder(axis: .vertical).frame(height: 44)

                // Next
                Button { vm.stepForward() } label: {
                    Text("→")
                        .font(.system(size: 14))
                        .foregroundStyle(vm.canGoForward ? DS.secondary : DS.dim)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.plain)
                .disabled(!vm.canGoForward)
                .keyboardShortcut(.rightArrow, modifiers: [])
            }
        }
        .background(Color.black)
    }
}
