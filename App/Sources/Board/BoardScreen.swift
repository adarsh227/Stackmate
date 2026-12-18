import SwiftUI
import GameCore

/// Temporary SwiftUI board so the project runs on day one.
/// It will be replaced by a SpriteKit BoardScene (docs/architecture.md, section 2).
struct BoardScreen: View {
    let session: GameSession
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text("Demo board").font(.title2.bold())
                Spacer()
                Button("Close") { dismiss() }
            }
            Grid(horizontalSpacing: 0, verticalSpacing: 0) {
                ForEach(0..<8, id: \.self) { row in
                    GridRow {
                        ForEach(0..<8, id: \.self) { col in
                            cell(Square(row, col))
                        }
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 8))
            Spacer()
        }
        .padding(16)
    }

    @ViewBuilder
    private func cell(_ square: Square) -> some View {
        let terrain = session.board.terrain(at: square)
        let isTarget = session.highlightedTargets.contains(square)
        ZStack {
            Rectangle().fill(color(for: terrain, square: square))
            if square == session.selected {
                Rectangle().strokeBorder(.yellow, lineWidth: 3)
            }
            if let piece = session.board.pieces[square] {
                PieceView(piece: piece)
            } else if isTarget {
                Circle().fill(.yellow).frame(width: 12, height: 12)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .contentShape(Rectangle())
        .onTapGesture { session.tap(square) }
        .accessibilityLabel(label(for: square))
    }

    private func color(for terrain: Terrain, square: Square) -> Color {
        switch terrain {
        case .wall: return Color(white: 0.45)
        case .gap: return .black
        case .floor: return (square.row + square.col).isMultiple(of: 2) ? Color(white: 0.30) : Color(white: 0.24)
        }
    }

    private func label(for square: Square) -> String {
        guard let piece = session.board.pieces[square] else { return "Empty square" }
        let bricks = piece.stack.map(\.rawValue).joined(separator: ", ")
        return "\(piece.side.rawValue) \(piece.base.rawValue), \(piece.stack.count) bricks \(bricks)"
    }
}

private struct PieceView: View {
    let piece: Piece

    var body: some View {
        VStack(spacing: 1) {
            ForEach(Array(piece.stack.enumerated()), id: \.offset) { _, brick in
                RoundedRectangle(cornerRadius: 2)
                    .fill(color(for: brick))
                    .frame(width: 24, height: 6)
            }
            Text(String(piece.base.rawValue.prefix(1)).uppercased())
                .font(.caption2.bold())
                .frame(width: 30, height: 13)
                .background(piece.side == .player ? Color(white: 0.92) : .black)
                .foregroundStyle(piece.side == .player ? .black : .red)
                .clipShape(RoundedRectangle(cornerRadius: 3))
        }
    }

    private func color(for brick: BrickKind) -> Color {
        switch brick {
        case .shield: return .blue
        case .laser: return .orange
        case .armor: return .gray
        case .jetpack: return .yellow
        case .magnet: return .purple
        case .bomb: return .green
        case .anchor: return .brown
        case .plate: return .white
        }
    }
}
