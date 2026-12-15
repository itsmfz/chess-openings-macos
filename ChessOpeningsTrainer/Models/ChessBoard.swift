import Foundation

// MARK: - Types

enum PieceType: Int, CaseIterable, Equatable, Hashable, Codable {
    case pawn, knight, bishop, rook, queen, king

    var symbol: String {
        switch self {
        case .pawn: "P"; case .knight: "N"; case .bishop: "B"
        case .rook: "R"; case .queen: "Q"; case .king: "K"
        }
    }

    var unicode: String {
        switch self {
        case .pawn: "♟"; case .knight: "♞"; case .bishop: "♝"
        case .rook: "♜"; case .queen: "♛"; case .king: "♚"
        }
    }
}

enum PieceColor: Int, Equatable, Hashable, Codable {
    case white, black
    var opposite: PieceColor { self == .white ? .black : .white }
}

struct Piece: Equatable, Hashable, Codable {
    let type: PieceType
    let color: PieceColor

    var unicodeSymbol: String {
        let whiteSymbols: [PieceType: String] = [
            .king: "♔", .queen: "♕", .rook: "♖",
            .bishop: "♗", .knight: "♘", .pawn: "♙"
        ]
        let blackSymbols: [PieceType: String] = [
            .king: "♚", .queen: "♛", .rook: "♜",
            .bishop: "♝", .knight: "♞", .pawn: "♟"
        ]
        return color == .white ? whiteSymbols[type]! : blackSymbols[type]!
    }

    var fenChar: Character {
        let c: Character = switch type {
        case .pawn: "p"; case .knight: "n"; case .bishop: "b"
        case .rook: "r"; case .queen: "q"; case .king: "k"
        }
        return color == .white ? Character(c.uppercased()) : c
    }
}

struct Square: Hashable, Equatable, Codable {
    let file: Int // 0=a … 7=h
    let rank: Int // 0=rank1 … 7=rank8

    init(file: Int, rank: Int) { self.file = file; self.rank = rank }

    init?(algebraic: String) {
        guard algebraic.count == 2 else { return nil }
        let chars = Array(algebraic)
        guard let f = "abcdefgh".firstIndex(of: chars[0]),
              let r = chars[1].wholeNumberValue,
              r >= 1, r <= 8 else { return nil }
        self.file = "abcdefgh".distance(from: "abcdefgh".startIndex, to: f)
        self.rank = r - 1
    }

    var algebraic: String {
        let fileChar = "abcdefgh"[String.Index(utf16Offset: file, in: "abcdefgh")]
        return "\(fileChar)\(rank + 1)"
    }

    var isValid: Bool { (0..<8).contains(file) && (0..<8).contains(rank) }

    static func + (lhs: Square, rhs: (Int, Int)) -> Square {
        Square(file: lhs.file + rhs.0, rank: lhs.rank + rhs.1)
    }
}

struct ChessMove: Equatable, Hashable {
    let from: Square
    let to: Square
    let promotion: PieceType?

    init(from: Square, to: Square, promotion: PieceType? = nil) {
        self.from = from; self.to = to; self.promotion = promotion
    }
}

struct CastlingRights: OptionSet, Codable {
    let rawValue: UInt8
    static let whiteKingside  = CastlingRights(rawValue: 1)
    static let whiteQueenside = CastlingRights(rawValue: 2)
    static let blackKingside  = CastlingRights(rawValue: 4)
    static let blackQueenside = CastlingRights(rawValue: 8)
    static let all: CastlingRights = [.whiteKingside, .whiteQueenside, .blackKingside, .blackQueenside]
}

// MARK: - Board

struct ChessBoard: Equatable, Codable {
    private var squares: [[Piece?]]   // [rank][file]
    var sideToMove: PieceColor
    var castlingRights: CastlingRights
    var enPassantSquare: Square?
    var halfmoveClock: Int
    var fullmoveNumber: Int

    static let startingFEN = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

    init() {
        squares = Array(repeating: Array(repeating: nil, count: 8), count: 8)
        sideToMove = .white
        castlingRights = .all
        enPassantSquare = nil
        halfmoveClock = 0
        fullmoveNumber = 1
    }

    init?(fen: String) {
        self.init()
        guard parseFEN(fen) else { return nil }
    }

    subscript(file: Int, rank: Int) -> Piece? {
        get { squares[rank][file] }
        set { squares[rank][file] = newValue }
    }

    subscript(square: Square) -> Piece? {
        get { squares[square.rank][square.file] }
        set { squares[square.rank][square.file] = newValue }
    }

    // MARK: FEN

    @discardableResult
    mutating func parseFEN(_ fen: String) -> Bool {
        let parts = fen.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
        guard parts.count >= 4 else { return false }

        squares = Array(repeating: Array(repeating: nil, count: 8), count: 8)
        let rankStrings = parts[0].split(separator: "/")
        guard rankStrings.count == 8 else { return false }

        for (ri, rankStr) in rankStrings.enumerated() {
            let rank = 7 - ri
            var file = 0
            for ch in rankStr {
                if let n = ch.wholeNumberValue { file += n }
                else if let p = pieceFrom(ch) { squares[rank][file] = p; file += 1 }
            }
        }

        sideToMove = parts[1] == "b" ? .black : .white

        castlingRights = []
        for ch in parts[2] {
            switch ch {
            case "K": castlingRights.insert(.whiteKingside)
            case "Q": castlingRights.insert(.whiteQueenside)
            case "k": castlingRights.insert(.blackKingside)
            case "q": castlingRights.insert(.blackQueenside)
            default: break
            }
        }

        enPassantSquare = parts[3] == "-" ? nil : Square(algebraic: parts[3])
        halfmoveClock = Int(parts.count > 4 ? parts[4] : "0") ?? 0
        fullmoveNumber = Int(parts.count > 5 ? parts[5] : "1") ?? 1
        return true
    }

    var fen: String {
        var s = ""
        for ri in stride(from: 7, through: 0, by: -1) {
            var empty = 0
            for fi in 0..<8 {
                if let p = squares[ri][fi] {
                    if empty > 0 { s += String(empty); empty = 0 }
                    s.append(p.fenChar)
                } else { empty += 1 }
            }
            if empty > 0 { s += String(empty) }
            if ri > 0 { s += "/" }
        }
        var castling = ""
        if castlingRights.contains(.whiteKingside)  { castling += "K" }
        if castlingRights.contains(.whiteQueenside) { castling += "Q" }
        if castlingRights.contains(.blackKingside)  { castling += "k" }
        if castlingRights.contains(.blackQueenside) { castling += "q" }
        s += " \(sideToMove == .white ? "w" : "b") \(castling.isEmpty ? "-" : castling)"
        s += " \(enPassantSquare?.algebraic ?? "-") \(halfmoveClock) \(fullmoveNumber)"
        return s
    }

    private func pieceFrom(_ ch: Character) -> Piece? {
        let color: PieceColor = ch.isUppercase ? .white : .black
        let t: PieceType? = switch ch.lowercased() {
        case "p": .pawn; case "n": .knight; case "b": .bishop
        case "r": .rook; case "q": .queen;  case "k": .king
        default: nil
        }
        return t.map { Piece(type: $0, color: color) }
    }

    // MARK: Move Generation

    func legalMoves(for color: PieceColor? = nil) -> [ChessMove] {
        let side = color ?? sideToMove
        var moves: [ChessMove] = []
        for rank in 0..<8 {
            for file in 0..<8 {
                let sq = Square(file: file, rank: rank)
                guard let p = self[sq], p.color == side else { continue }
                moves.append(contentsOf: pseudoLegal(from: sq))
            }
        }
        return moves.filter { isLegal($0) }
    }

    private func pseudoLegal(from sq: Square) -> [ChessMove] {
        guard let piece = self[sq] else { return [] }
        var moves: [ChessMove] = []
        let c = piece.color

        switch piece.type {
        case .pawn:
            let dir = c == .white ? 1 : -1
            let startRank = c == .white ? 1 : 6
            let promRank  = c == .white ? 7 : 0

            let push1 = sq + (0, dir)
            if push1.isValid && self[push1] == nil {
                if push1.rank == promRank {
                    for pt in [PieceType.queen, .rook, .bishop, .knight] {
                        moves.append(ChessMove(from: sq, to: push1, promotion: pt))
                    }
                } else {
                    moves.append(ChessMove(from: sq, to: push1))
                    if sq.rank == startRank {
                        let push2 = sq + (0, 2 * dir)
                        if push2.isValid && self[push2] == nil {
                            moves.append(ChessMove(from: sq, to: push2))
                        }
                    }
                }
            }
            for df in [-1, 1] {
                let cap = sq + (df, dir)
                if cap.isValid {
                    if let t = self[cap], t.color != c {
                        if cap.rank == promRank {
                            for pt in [PieceType.queen, .rook, .bishop, .knight] {
                                moves.append(ChessMove(from: sq, to: cap, promotion: pt))
                            }
                        } else {
                            moves.append(ChessMove(from: sq, to: cap))
                        }
                    } else if enPassantSquare == cap {
                        moves.append(ChessMove(from: sq, to: cap))
                    }
                }
            }

        case .knight:
            for (df, dr) in [(-2,-1),(-2,1),(-1,-2),(-1,2),(1,-2),(1,2),(2,-1),(2,1)] as [(Int,Int)] {
                let to = sq + (df, dr)
                if to.isValid && self[to]?.color != c { moves.append(ChessMove(from: sq, to: to)) }
            }

        case .bishop:
            moves.append(contentsOf: slides(from: sq, dirs: [(-1,-1),(-1,1),(1,-1),(1,1)]))

        case .rook:
            moves.append(contentsOf: slides(from: sq, dirs: [(-1,0),(1,0),(0,-1),(0,1)]))

        case .queen:
            moves.append(contentsOf: slides(from: sq, dirs: [(-1,-1),(-1,1),(1,-1),(1,1),(-1,0),(1,0),(0,-1),(0,1)]))

        case .king:
            for (df, dr) in [(-1,-1),(-1,0),(-1,1),(0,-1),(0,1),(1,-1),(1,0),(1,1)] as [(Int,Int)] {
                let to = sq + (df, dr)
                if to.isValid && self[to]?.color != c { moves.append(ChessMove(from: sq, to: to)) }
            }
            moves.append(contentsOf: castlingMoves(color: c))
        }
        return moves
    }

    private func slides(from sq: Square, dirs: [(Int,Int)]) -> [ChessMove] {
        guard let c = self[sq]?.color else { return [] }
        var moves: [ChessMove] = []
        for (df, dr) in dirs {
            var cur = sq + (df, dr)
            while cur.isValid {
                if let t = self[cur] {
                    if t.color != c { moves.append(ChessMove(from: sq, to: cur)) }
                    break
                }
                moves.append(ChessMove(from: sq, to: cur))
                cur = cur + (df, dr)
            }
        }
        return moves
    }

    private func castlingMoves(color c: PieceColor) -> [ChessMove] {
        var moves: [ChessMove] = []
        let rank = c == .white ? 0 : 7
        let kingSquare = Square(file: 4, rank: rank)
        guard self[kingSquare] == Piece(type: .king, color: c) else { return [] }
        guard !isInCheck(color: c) else { return [] }

        let ksRight: CastlingRights = c == .white ? .whiteKingside : .blackKingside
        if castlingRights.contains(ksRight) {
            let f5 = Square(file: 5, rank: rank), g1 = Square(file: 6, rank: rank)
            if self[f5] == nil && self[g1] == nil,
               !attacked(f5, by: c.opposite), !attacked(g1, by: c.opposite) {
                moves.append(ChessMove(from: kingSquare, to: g1))
            }
        }
        let qsRight: CastlingRights = c == .white ? .whiteQueenside : .blackQueenside
        if castlingRights.contains(qsRight) {
            let d1 = Square(file: 3, rank: rank), c1 = Square(file: 2, rank: rank), b1 = Square(file: 1, rank: rank)
            if self[d1] == nil && self[c1] == nil && self[b1] == nil,
               !attacked(d1, by: c.opposite), !attacked(c1, by: c.opposite) {
                moves.append(ChessMove(from: kingSquare, to: c1))
            }
        }
        return moves
    }

    func isLegal(_ move: ChessMove) -> Bool {
        var b = self
        b.applyMove(move)
        return !b.isInCheck(color: move.from.isValid ? (self[move.from]?.color ?? sideToMove) : sideToMove)
    }

    func isInCheck(color c: PieceColor) -> Bool {
        guard let kingSq = findKing(color: c) else { return false }
        return attacked(kingSq, by: c.opposite)
    }

    func findKing(color c: PieceColor) -> Square? {
        for r in 0..<8 { for f in 0..<8 {
            let sq = Square(file: f, rank: r)
            if self[sq] == Piece(type: .king, color: c) { return sq }
        }}
        return nil
    }

    func attacked(_ sq: Square, by c: PieceColor) -> Bool {
        // Knights
        for (df, dr) in [(-2,-1),(-2,1),(-1,-2),(-1,2),(1,-2),(1,2),(2,-1),(2,1)] as [(Int,Int)] {
            let from = sq + (df, dr)
            if from.isValid, let p = self[from], p.color == c && p.type == .knight { return true }
        }
        // Pawns
        let pd = c == .white ? -1 : 1
        for df in [-1, 1] {
            let from = sq + (df, pd)
            if from.isValid, let p = self[from], p.color == c && p.type == .pawn { return true }
        }
        // King
        for (df, dr) in [(-1,-1),(-1,0),(-1,1),(0,-1),(0,1),(1,-1),(1,0),(1,1)] as [(Int,Int)] {
            let from = sq + (df, dr)
            if from.isValid, let p = self[from], p.color == c && p.type == .king { return true }
        }
        // Rook/Queen
        for (df, dr) in [(-1,0),(1,0),(0,-1),(0,1)] as [(Int,Int)] {
            var cur = sq + (df, dr)
            while cur.isValid {
                if let p = self[cur] {
                    if p.color == c && (p.type == .rook || p.type == .queen) { return true }
                    break
                }
                cur = cur + (df, dr)
            }
        }
        // Bishop/Queen
        for (df, dr) in [(-1,-1),(-1,1),(1,-1),(1,1)] as [(Int,Int)] {
            var cur = sq + (df, dr)
            while cur.isValid {
                if let p = self[cur] {
                    if p.color == c && (p.type == .bishop || p.type == .queen) { return true }
                    break
                }
                cur = cur + (df, dr)
            }
        }
        return false
    }

    // MARK: Apply Move

    @discardableResult
    mutating func applyMove(_ move: ChessMove) -> Piece? {
        guard let piece = self[move.from] else { return nil }
        let captured = self[move.to]
        var capturedPiece = captured

        // En passant
        if piece.type == .pawn, let ep = enPassantSquare, move.to == ep {
            let capRank = piece.color == .white ? ep.rank - 1 : ep.rank + 1
            capturedPiece = self[Square(file: ep.file, rank: capRank)]
            self[Square(file: ep.file, rank: capRank)] = nil
        }

        enPassantSquare = nil
        if piece.type == .pawn && abs(move.to.rank - move.from.rank) == 2 {
            enPassantSquare = Square(file: move.from.file, rank: (move.from.rank + move.to.rank) / 2)
        }

        self[move.from] = nil
        self[move.to] = move.promotion.map { Piece(type: $0, color: piece.color) } ?? piece

        // Castling rook
        if piece.type == .king {
            let rank = piece.color == .white ? 0 : 7
            if move.from.file == 4 {
                if move.to.file == 6 {
                    self[Square(file: 7, rank: rank)] = nil
                    self[Square(file: 5, rank: rank)] = Piece(type: .rook, color: piece.color)
                } else if move.to.file == 2 {
                    self[Square(file: 0, rank: rank)] = nil
                    self[Square(file: 3, rank: rank)] = Piece(type: .rook, color: piece.color)
                }
            }
            if piece.color == .white { castlingRights.remove([.whiteKingside, .whiteQueenside]) }
            else { castlingRights.remove([.blackKingside, .blackQueenside]) }
        }
        if piece.type == .rook {
            switch move.from {
            case Square(file: 0, rank: 0): castlingRights.remove(.whiteQueenside)
            case Square(file: 7, rank: 0): castlingRights.remove(.whiteKingside)
            case Square(file: 0, rank: 7): castlingRights.remove(.blackQueenside)
            case Square(file: 7, rank: 7): castlingRights.remove(.blackKingside)
            default: break
            }
        }

        halfmoveClock = (piece.type == .pawn || capturedPiece != nil) ? 0 : halfmoveClock + 1
        if sideToMove == .black { fullmoveNumber += 1 }
        sideToMove = sideToMove.opposite
        return capturedPiece
    }

    var isCheckmate: Bool { isInCheck(color: sideToMove) && legalMoves().isEmpty }
    var isStalemate:  Bool { !isInCheck(color: sideToMove) && legalMoves().isEmpty }
    var isDraw:       Bool { halfmoveClock >= 100 || isStalemate }

    // MARK: SAN

    func san(for move: ChessMove) -> String {
        guard let piece = self[move.from] else { return "" }

        if piece.type == .king {
            if move.to.file - move.from.file == 2  { return "O-O" }
            if move.from.file - move.to.file == 2  { return "O-O-O" }
        }

        var b = self; b.applyMove(move)
        let suffix = b.isCheckmate ? "#" : b.isInCheck(color: b.sideToMove) ? "+" : ""
        let isCapture = self[move.to] != nil || (piece.type == .pawn && move.from.file != move.to.file)

        if piece.type == .pawn {
            let fileStr = isCapture ? String("abcdefgh"[String.Index(utf16Offset: move.from.file, in: "abcdefgh")]) : ""
            return "\(fileStr)\(isCapture ? "x" : "")\(move.to.algebraic)\(move.promotion.map { "=\($0.symbol)" } ?? "")\(suffix)"
        }

        let ambiguous = legalMoves(for: piece.color).filter {
            $0 != move && self[$0.from]?.type == piece.type && $0.to == move.to
        }
        var disambig = ""
        if !ambiguous.isEmpty {
            if !ambiguous.contains(where: { $0.from.file == move.from.file }) {
                disambig = String("abcdefgh"[String.Index(utf16Offset: move.from.file, in: "abcdefgh")])
            } else if !ambiguous.contains(where: { $0.from.rank == move.from.rank }) {
                disambig = String(move.from.rank + 1)
            } else {
                disambig = move.from.algebraic
            }
        }
        return "\(piece.type.symbol)\(disambig)\(isCapture ? "x" : "")\(move.to.algebraic)\(suffix)"
    }

    func move(fromSAN notation: String) -> ChessMove? {
        let clean = notation.replacingOccurrences(of: "[+#!?]", with: "", options: .regularExpression)
        if clean == "O-O" || clean == "0-0" {
            let r = sideToMove == .white ? 0 : 7
            return legalMoves().first { $0.from == Square(file: 4, rank: r) && $0.to == Square(file: 6, rank: r) }
        }
        if clean == "O-O-O" || clean == "0-0-0" {
            let r = sideToMove == .white ? 0 : 7
            return legalMoves().first { $0.from == Square(file: 4, rank: r) && $0.to == Square(file: 2, rank: r) }
        }
        return legalMoves().first { san(for: $0) == notation || san(for: $0) == clean }
    }

    static func starting() -> ChessBoard {
        ChessBoard(fen: startingFEN)!
    }
}
