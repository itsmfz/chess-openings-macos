import SwiftUI

struct VariationTreeView: View {
    let opening: Opening
    @EnvironmentObject private var appState: AppState

    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(opening.moves.enumerated()), id: \.offset) { idx, move in
                    MoveNodeView(
                        index: idx,
                        move: move,
                        progress: appState.progressFor(opening)
                    )
                }
            }
            .padding(20)
        }
        .navigationTitle("Variation Tree — \(opening.displayTitle)")
    }
}

struct MoveNodeView: View {
    let index: Int
    let move: OpeningMove
    let progress: OpeningProgress

    var moveNumber: String {
        let n = (index / 2) + 1
        return index % 2 == 0 ? "\(n)." : ""
    }

    var body: some View {
        HStack(spacing: 0) {
            // Connector line
            if index > 0 {
                Rectangle()
                    .fill(Color.secondary.opacity(0.3))
                    .frame(width: 2, height: 20)
                    .padding(.leading, 19)
            }
        }
        HStack(alignment: .center, spacing: 8) {
            Circle()
                .fill(nodeColor)
                .frame(width: 10, height: 10)
                .overlay(Circle().stroke(Color.white, lineWidth: 1))

            if !moveNumber.isEmpty {
                Text(moveNumber)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, alignment: .trailing)
            } else {
                Spacer().frame(width: 32)
            }

            Text(move.san)
                .font(.system(.callout, design: .monospaced, weight: .medium))

            Text(move.side)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
                .padding(.vertical, 2)
                .background(Color.secondary.opacity(0.1))
                .clipShape(Capsule())
        }
        .padding(.leading, 14)
    }

    private var nodeColor: Color {
        move.side == "white" ? .white.opacity(0.9) : Color(white: 0.25)
    }
}
