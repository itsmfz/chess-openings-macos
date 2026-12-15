import SwiftUI

// MARK: — Piece rendering helpers

private extension Piece {
    var filledSymbol: String {
        switch type {
        case .king:   "♚"; case .queen:  "♛"; case .rook:   "♜"
        case .bishop: "♝"; case .knight: "♞"; case .pawn:   "♟"
        }
    }

    var fillColor: Color {
        color == .white ? DS.whitePiece : DS.blackPiece
    }

    var strokeColor: Color {
        color == .white
            ? Color(white: 0.08)
            : DS.gold.opacity(0.3)
    }
}

// MARK: — Square View

struct SquareView: View {
    let square: Square
    let piece: Piece?
    let size: CGFloat
    let isLight: Bool
    var isSelected: Bool = false
    var isLegalTarget: Bool = false
    var isLastMove: Bool = false
    var isHighlighted: Bool = false
    var flashColor: Color? = nil

    var body: some View {
        ZStack {
            // Base square — near-black
            (isLight ? DS.lightSquare : DS.darkSquare)

            // Last move: 8% gold tint
            if isLastMove {
                DS.gold.opacity(0.08)
            }

            // Highlighted square (book hints)
            if isHighlighted {
                DS.gold.opacity(0.12)
            }

            // Transient flash (correct = green, wrong = red)
            if let flash = flashColor {
                flash.opacity(0.35)
            }

            // Legal move indicator
            if isLegalTarget {
                if piece != nil {
                    // Capture ring
                    Rectangle()
                        .stroke(DS.gold.opacity(0.6), lineWidth: 1)
                } else {
                    // Empty square dot
                    Circle()
                        .fill(DS.gold.opacity(0.6))
                        .frame(width: 4, height: 4)
                }
            }

            // Piece
            if let piece {
                Text(piece.filledSymbol)
                    .font(.system(size: size * 0.72))
                    .foregroundStyle(piece.fillColor)
                    .shadow(color: piece.strokeColor, radius: 1, x:  1.5, y:  1.5)
                    .shadow(color: piece.strokeColor, radius: 1, x: -1.5, y: -1.5)
                    .shadow(color: piece.strokeColor, radius: 1, x:  1.5, y: -1.5)
                    .shadow(color: piece.strokeColor, radius: 1, x: -1.5, y:  1.5)
            }

            // Selected square: 1px gold border, no fill
            if isSelected {
                Rectangle()
                    .stroke(DS.gold, lineWidth: 1)
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: — Arrow Overlay (thin gold lines)

struct ArrowOverlay: View {
    let arrows: [BoardArrow]
    let squareSize: CGFloat
    let flipped: Bool

    var body: some View {
        Canvas { ctx, _ in
            for arrow in arrows {
                guard let from = Square(algebraic: arrow.from),
                      let to   = Square(algebraic: arrow.to) else { continue }
                drawArrow(ctx: ctx, from: center(of: from), to: center(of: to))
            }
        }
        .allowsHitTesting(false)
    }

    private func center(of sq: Square) -> CGPoint {
        let file = flipped ? 7 - sq.file : sq.file
        let rank = flipped ? sq.rank : 7 - sq.rank
        return CGPoint(
            x: CGFloat(file) * squareSize + squareSize / 2,
            y: CGFloat(rank) * squareSize + squareSize / 2
        )
    }

    private func drawArrow(ctx: GraphicsContext, from: CGPoint, to: CGPoint) {
        let dx = to.x - from.x, dy = to.y - from.y
        let len = sqrt(dx*dx + dy*dy)
        guard len > 0 else { return }
        let nx = dx/len, ny = dy/len
        let headLen: CGFloat = squareSize * 0.25
        let shaftEnd = CGPoint(x: to.x - nx * headLen, y: to.y - ny * headLen)

        // Shaft: 1pt gold line
        var shaft = Path()
        shaft.move(to: from)
        shaft.addLine(to: shaftEnd)
        ctx.stroke(shaft, with: .color(DS.gold), style: StrokeStyle(lineWidth: 1, lineCap: .round))

        // Arrowhead: small triangle
        let hw: CGFloat = squareSize * 0.07
        let px = -ny * hw, py = nx * hw
        var head = Path()
        head.move(to: to)
        head.addLine(to: CGPoint(x: shaftEnd.x + px, y: shaftEnd.y + py))
        head.addLine(to: CGPoint(x: shaftEnd.x - px, y: shaftEnd.y - py))
        head.closeSubpath()
        ctx.fill(head, with: .color(DS.gold))
    }
}

// MARK: — Board View

struct BoardView: View {
    let board: ChessBoard
    var perspective: PieceColor = .white
    var selectedSquare: Square? = nil
    var legalTargets: [Square] = []
    var lastMove: ChessMove? = nil
    var arrows: [BoardArrow] = []
    var highlightSquares: [String] = []
    var flashSquares: [String: Color] = [:]
    var showCoordinates: Bool = true
    var onSquareTapped: ((Square) -> Void)? = nil
    var onDrop: ((Square, Square) -> Void)? = nil

    @State private var draggingFrom: Square? = nil

    var body: some View {
        GeometryReader { geo in
            let coordSpace: CGFloat = showCoordinates ? 16 : 0
            let boardSize = min(geo.size.width, geo.size.height) - coordSpace
            let sq = boardSize / 8

            ZStack(alignment: .topLeading) {
                // Board grid
                VStack(spacing: 0) {
                    ForEach(ranks, id: \.self) { rank in
                        HStack(spacing: 0) {
                            ForEach(files, id: \.self) { file in
                                let square = Square(file: file, rank: rank)
                                SquareView(
                                    square: square,
                                    piece: draggingFrom == square ? nil : board[square],
                                    size: sq,
                                    isLight: (file + rank) % 2 == 1,
                                    isSelected: selectedSquare == square,
                                    isLegalTarget: legalTargets.contains(square),
                                    isLastMove: lastMove?.from == square || lastMove?.to == square,
                                    isHighlighted: highlightSquares.contains(square.algebraic),
                                    flashColor: flashSquares[square.algebraic]
                                )
                                .contentShape(Rectangle())
                                .onTapGesture { onSquareTapped?(square) }
                                .onDrag {
                                    if board[square] != nil { draggingFrom = square }
                                    return NSItemProvider(object: square.algebraic as NSString)
                                }
                                .onDrop(of: [.text], isTargeted: nil) { providers in
                                    providers.first?.loadObject(ofClass: NSString.self) { item, _ in
                                        if let alg = item as? String,
                                           let from = Square(algebraic: alg) {
                                            DispatchQueue.main.async {
                                                draggingFrom = nil
                                                onDrop?(from, square)
                                            }
                                        }
                                    }
                                    return true
                                }
                            }
                        }
                    }
                }
                .offset(x: coordSpace, y: coordSpace)
                .frame(width: boardSize, height: boardSize)

                // Arrow overlay
                ArrowOverlay(arrows: arrows, squareSize: sq, flipped: perspective == .black)
                    .frame(width: boardSize, height: boardSize)
                    .offset(x: coordSpace, y: coordSpace)

                // Coordinate labels outside the board
                if showCoordinates {
                    CoordinatesView(
                        squareSize: sq,
                        boardOffset: coordSpace,
                        flipped: perspective == .black
                    )
                    .frame(width: boardSize + coordSpace, height: boardSize + coordSpace)
                }
            }
            .frame(width: boardSize + coordSpace, height: boardSize + coordSpace)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private var ranks: [Int] {
        perspective == .white ? Array(stride(from: 7, through: 0, by: -1)) : Array(0..<8)
    }
    private var files: [Int] {
        perspective == .white ? Array(0..<8) : Array(stride(from: 7, through: 0, by: -1))
    }
}

// MARK: — Coordinates

struct CoordinatesView: View {
    let squareSize: CGFloat
    let boardOffset: CGFloat
    let flipped: Bool

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Rank numbers (1–8) on the left
            VStack(spacing: 0) {
                Spacer().frame(height: boardOffset)
                ForEach(0..<8, id: \.self) { i in
                    let ri = flipped ? i + 1 : 8 - i
                    Text(String(ri))
                        .font(.mono(8))
                        .foregroundStyle(DS.dim)
                        .frame(width: boardOffset, height: squareSize, alignment: .center)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // File letters (a–h) on the bottom
            HStack(spacing: 0) {
                Spacer().frame(width: boardOffset)
                ForEach(0..<8, id: \.self) { i in
                    let fi = flipped ? 7 - i : i
                    let letter = String("abcdefgh"[String.Index(utf16Offset: fi, in: "abcdefgh")])
                    Text(letter)
                        .font(.mono(8))
                        .foregroundStyle(DS.dim)
                        .frame(width: squareSize, alignment: .center)
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
    }
}
