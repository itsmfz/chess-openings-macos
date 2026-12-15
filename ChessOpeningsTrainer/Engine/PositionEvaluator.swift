import Foundation

// Evaluates positions before/after wrong moves to show consequence
@MainActor
final class PositionEvaluator: ObservableObject {
    @Published var evalBefore: Double? = nil
    @Published var evalAfter: Double? = nil
    @Published var isEvaluating: Bool = false

    private let engine = StockfishBridge()

    func startEngine() {
        guard !engine.isRunning else { return }
        try? engine.start()
    }

    func stopEngine() { engine.stop() }

    var evalDelta: Double? {
        guard let before = evalBefore, let after = evalAfter else { return nil }
        return after - before
    }

    var evalDeltaDescription: String {
        guard let delta = evalDelta else { return "" }
        let sign = delta >= 0 ? "+" : ""
        return "\(sign)\(String(format: "%.2f", delta)) pawns"
    }

    func evaluate(beforeFEN: String, afterFEN: String, depth: Int = 12) async {
        guard engine.isRunning else { return }
        isEvaluating = true
        defer { isEvaluating = false }

        async let before = try? engine.evaluate(fen: beforeFEN, depth: depth)
        async let after  = try? engine.evaluate(fen: afterFEN,  depth: depth)

        let (b, a) = await (before, after)
        evalBefore = b
        evalAfter  = a
    }
}
