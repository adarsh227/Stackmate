import SwiftUI
import GameCore

/// A base plate marked with its chess piece, and its bricks stacked on top.
struct PieceView: View {
    let piece: Piece
    /// 1 on the board, larger elsewhere.
    var scale: CGFloat = 1
    /// Slims the bricks of a tall stack, so on the board it barely covers the square above.
    var fitsSquare = false

    var body: some View {
        VStack(spacing: scale * (fitsSquare ? 0.5 : 1)) {
            HStack(spacing: 6 * scale) {
                ForEach(0..<2, id: \.self) { _ in
                    UnevenRoundedRectangle(topLeadingRadius: 2 * scale, topTrailingRadius: 2 * scale)
                        .fill(piece.stack.first?.color ?? baseColor)
                        .frame(width: 7 * scale, height: 2.5 * scale)
                }
            }
            .padding(.bottom, -scale)
            ForEach(Array(piece.stack.enumerated()), id: \.offset) { _, brick in
                RoundedRectangle(cornerRadius: min(2 * scale, brickHeight / 3))
                    .fill(brick.color)
                    .overlay(alignment: .bottom) { Rectangle().fill(.black.opacity(0.25)).frame(height: brickHeight / 4) }
                    .frame(width: 28 * scale, height: brickHeight)
            }
            PieceSymbol(base: piece.base)
                .fill(piece.side == .player ? Color(hex: 0x1A1F26) : Color(hex: 0xFF8A8A))
                .frame(width: 21 * scale, height: 21 * scale)
                .frame(width: 37 * scale, height: 25 * scale)
                .background(baseColor, in: RoundedRectangle(cornerRadius: 5 * scale))
                .overlay {
                    if piece.side == .enemy {
                        RoundedRectangle(cornerRadius: 5 * scale).strokeBorder(Theme.danger, lineWidth: 1.5 * scale)
                    }
                }
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
        .padding(.bottom, 2 * scale)
    }

    private var brickHeight: CGFloat {
        guard fitsSquare else { return 8 * scale }
        switch piece.stack.count {
        case ...2: return 7 * scale
        case 3: return 5.5 * scale
        case 4: return 4.5 * scale
        default: return 4 * scale
        }
    }

    private var baseColor: Color { piece.side == .player ? Theme.playerBase : Theme.enemyBase }
}
