import Foundation

// Stockfish UCI bridge — wraps bundled Stockfish binary
// Drop stockfish binary into Resources/ and set STOCKFISH_PATH in Info.plist
final class StockfishBridge {
    private var process: Process?
    private var stdin: Pipe?
    private var stdout: Pipe?
    private var outputBuffer = ""
    private var responseHandlers: [(String) -> Void] = []
    private let lock = NSLock()

    var isRunning: Bool { process?.isRunning ?? false }

    func start() throws {
        guard !isRunning else { return }

        guard let binaryURL = Bundle.main.url(forResource: "stockfish", withExtension: nil) else {
            throw StockfishError.binaryNotFound
        }

        let proc = Process()
        let inPipe  = Pipe()
        let outPipe = Pipe()

        proc.executableURL = binaryURL
        proc.standardInput  = inPipe
        proc.standardOutput = outPipe
        proc.standardError  = Pipe()

        outPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty, let text = String(data: data, encoding: .utf8) else { return }
            self?.handleOutput(text)
        }

        try proc.run()
        self.process = proc
        self.stdin   = inPipe
        self.stdout  = outPipe

        send("uci")
        send("isready")
    }

    func stop() {
        send("quit")
        process?.terminate()
        process = nil
        stdin = nil
        stdout = nil
    }

    func send(_ command: String) {
        guard let pipe = stdin else { return }
        let data = (command + "\n").data(using: .utf8)!
        pipe.fileHandleForWriting.write(data)
    }

    func evaluate(fen: String, depth: Int = 15) async throws -> Double {
        guard isRunning else { throw StockfishError.notRunning }
        return try await withCheckedThrowingContinuation { cont in
            var resolved = false
            addResponseHandler { [weak self] line in
                guard !resolved, line.hasPrefix("info depth \(depth)") else { return }
                let score = self?.parseCentipawns(from: line) ?? 0.0
                resolved = true
                cont.resume(returning: score)
            }
            send("position fen \(fen)")
            send("go depth \(depth)")
        }
    }

    private func parseCentipawns(from line: String) -> Double {
        let parts = line.split(separator: " ")
        for (i, p) in parts.enumerated() {
            if p == "cp", i + 1 < parts.count, let v = Double(parts[i + 1]) {
                return v / 100.0
            }
            if p == "mate", i + 1 < parts.count, let m = Int(parts[i + 1]) {
                return m > 0 ? 100.0 : -100.0
            }
        }
        return 0.0
    }

    private func addResponseHandler(_ handler: @escaping (String) -> Void) {
        lock.lock()
        responseHandlers.append(handler)
        lock.unlock()
    }

    private func handleOutput(_ text: String) {
        let lines = text.components(separatedBy: "\n")
        lock.lock()
        let handlers = responseHandlers
        lock.unlock()
        for line in lines where !line.isEmpty {
            for handler in handlers { handler(line) }
        }
    }
}

enum StockfishError: LocalizedError {
    case binaryNotFound
    case notRunning

    var errorDescription: String? {
        switch self {
        case .binaryNotFound: "Stockfish binary not found in app bundle. Add it to Resources/."
        case .notRunning:     "Stockfish engine is not running."
        }
    }
}
