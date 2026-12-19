import SwiftUI
import GameCore

/// A base plate with its bricks stacked on top. Taller stacks rise above the square.
struct PieceView: View {
    let piece: Piece
    /// 1 on the board, larger in the build phase.
    var scale: CGFloat = 1

    var body: some View {
        VStack(spacing: scale) {
            HStack(spacing: 6 * scale) {
                ForEach(0..<2, id: \.self) { _ in
                    UnevenRoundedRectangle(topLeadingRadius: 2 * scale, topTrailingRadius: 2 * scale)
                        .fill(piece.stack.first?.color ?? baseColor)
                        .frame(width: 7 * scale, height: 3 * scale)
                }
            }
            .padding(.bottom, -scale)
            ForEach(Array(piece.stack.enumerated()), id: \.offset) { _, brick in
                RoundedRectangle(cornerRadius: 2 * scale)
                    .fill(brick.color)
                    .overlay(alignment: .bottom) { Rectangle().fill(.black.opacity(0.25)).frame(height: 2 * scale) }
                    .frame(width: 26 * scale, height: 8 * scale)
            }
            Text(piece.base.letter)
                .font(.system(size: 10 * scale, weight: .bold, design: .rounded))
                .foregroundStyle(piece.side == .player ? Color(hex: 0x1A1F26) : Color(hex: 0xFF8A8A))
                .frame(width: 34 * scale, height: 14 * scale)
                .background(baseColor, in: RoundedRectangle(cornerRadius: 4 * scale))
                .overlay {
                    if piece.side == .enemy {
                        RoundedRectangle(cornerRadius: 4 * scale).strokeBorder(Theme.danger, lineWidth: 1.5 * scale)
                    }
                }
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
        .padding(.bottom, 5 * scale)
    }

    private var baseColor: Color { piece.side == .player ? Theme.playerBase : Theme.enemyBase }
}
