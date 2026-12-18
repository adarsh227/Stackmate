import SwiftUI
import GameCore

/// The battle screen. See docs/functional-spec.md, section 7.2.
/// The board is drawn with SwiftUI for now; SpriteKit comes with the polish step.
struct BoardScreen: View {
    let session: GameSession
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: 12) {
                header
                intentBanner
                BoardGrid(session: session)
                    .layoutPriority(1) // Full-width board first; the info panel takes what is left.
                infoPanel
                actions
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)

            if session.board.outcome != .ongoing {
                outcomeOverlay
            }
        }
        .foregroundStyle(Theme.text)
        .sensoryFeedback(.impact(weight: .light), trigger: session.moveCount)
        .sensoryFeedback(.impact(weight: .heavy), trigger: session.captureCount)
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("DEMO BOARD").font(.caption.weight(.semibold)).foregroundStyle(Theme.muted)
                Text("Crossfire").font(.title2.bold())
            }
            Spacer()
            Menu {
                Button("Restart board", systemImage: "arrow.counterclockwise") { session.restart() }
                Button("Quit to home", systemImage: "house") { dismiss() }
            } label: {
                Image(systemName: "line.3.horizontal")
                    .font(.title3)
                    .frame(width: 44, height: 44)
                    .background(Theme.raised, in: RoundedRectangle(cornerRadius: 12))
            }
            .accessibilityLabel("Menu")
        }
    }

    private var intentBanner: some View {
        HStack(alignment: .top, spacing: 10) {
            Circle().fill(Theme.danger).frame(width: 10, height: 10).padding(.top, 4)
            Text(session.intentText)
                .font(.subheadline)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .background(Color(hex: 0x2A1C22), in: RoundedRectangle(cornerRadius: 12))
        .animation(.default, value: session.intentText)
    }

    @ViewBuilder
    private var infoPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let piece = session.selectedPiece {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(piece.side == .player ? "Your" : "Enemy") \(piece.base.displayName) · \(piece.stack.count) bricks")
                        .font(.headline)
                    Spacer()
                }
                if piece.stack.isEmpty {
                    Text("No bricks yet. Capture enemies and move onto loose bricks to pick them up.")
                        .font(.footnote).foregroundStyle(Theme.muted)
                }
                ForEach(Array(piece.stack.enumerated()), id: \.offset) { _, brick in
                    HStack(spacing: 10) {
                        RoundedRectangle(cornerRadius: 2).fill(brick.color).frame(width: 18, height: 8)
                        Text(brick.title).font(.footnote.bold()).frame(width: 64, alignment: .leading)
                        Text(brick.summary).font(.footnote).foregroundStyle(Theme.muted)
                    }
                }
            } else {
                Text("Tap one of your pieces to see where it can move. Tap an enemy to inspect it.")
                    .font(.footnote).foregroundStyle(Theme.muted)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 16))
    }

    private var actions: some View {
        HStack(spacing: 10) {
            Button { session.undo() } label: {
                Text("Undo").font(.headline).frame(maxWidth: .infinity, minHeight: 52)
            }
            .background(Theme.raised, in: RoundedRectangle(cornerRadius: 14))
            .disabled(!session.canUndo)
            .opacity(session.canUndo ? 1 : 0.4)

            Button { session.endTurn() } label: {
                Text(session.aiThinking ? "Enemy turn…" : "End turn")
                    .font(.headline).foregroundStyle(Color(hex: 0x1A1206))
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .background(Theme.accent, in: RoundedRectangle(cornerRadius: 14))
            .disabled(!session.canEndTurn)
            .opacity(session.canEndTurn ? 1 : 0.5)
            .layoutPriority(1)
        }
    }

    private var outcomeOverlay: some View {
        let won = session.board.outcome == .playerWon
        return VStack(spacing: 16) {
            Text(won ? "Board cleared!" : "Your King fell")
                .font(.largeTitle.bold())
            Text(won ? "The enemy boss shattered into bricks." : "The enemy broke through. Try a different plan.")
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
            Button { session.restart() } label: {
                Text("Play again").font(.headline).foregroundStyle(Color(hex: 0x1A1206))
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .background(Theme.accent, in: RoundedRectangle(cornerRadius: 14))
            Button("Home") { dismiss() }.frame(minHeight: 44)
        }
        .padding(24)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 22))
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black.opacity(0.5))
    }
}

private struct BoardGrid: View {
    private static let labelSize: CGFloat = 14
    let session: GameSession

    var body: some View {
        let targets = session.highlightedTargets
        Grid(horizontalSpacing: 0, verticalSpacing: 0) {
            ForEach(0..<8, id: \.self) { row in
                GridRow {
                    BoardLabel(text: String(Square(row, 0).name.suffix(1)))
                        .frame(width: Self.labelSize)
                    ForEach(0..<8, id: \.self) { col in
                        let square = Square(row, col)
                        SquareView(
                            square: square,
                            terrain: session.board.terrain(at: square),
                            piece: session.board.pieces[square],
                            loose: session.board.looseBricks[square] ?? [],
                            isSelected: session.selected == square,
                            isTarget: targets.contains(square),
                            isThreatened: session.threatened.contains(square)
                        )
                        .onTapGesture { session.tap(square) }
                    }
                }
            }
            GridRow {
                Color.clear.frame(width: Self.labelSize, height: Self.labelSize)
                ForEach(0..<8, id: \.self) { col in
                    BoardLabel(text: String(Square(0, col).name.prefix(1)))
                        .frame(height: Self.labelSize)
                }
            }
        }
        .padding([.top, .trailing], 8)
        .padding([.bottom, .leading], 3)
        .background(Theme.raised, in: RoundedRectangle(cornerRadius: 16))
        .animation(.spring(duration: 0.25), value: session.moveCount)
    }
}

/// A row number or column letter on the board's edge. Matches `Square.name`.
/// Hidden from VoiceOver because every square already reads out its name.
private struct BoardLabel: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .foregroundStyle(Theme.muted)
            .accessibilityHidden(true)
    }
}

private struct SquareView: View {
    let square: Square
    let terrain: Terrain
    let piece: Piece?
    let loose: [BrickKind]
    let isSelected: Bool
    let isTarget: Bool
    let isThreatened: Bool

    var body: some View {
        // The contents are an overlay so a tall stack can't stretch its row or column.
        Rectangle().fill(fill)
            .aspectRatio(1, contentMode: .fit)
            .overlay { contents }
            .contentShape(Rectangle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
            .accessibilityAddTraits(.isButton)
    }

    private var contents: some View {
        ZStack {
            if terrain == .floor && piece == nil {
                Circle().fill(.white.opacity(0.06)).frame(width: 12, height: 12)
            }
            if isThreatened {
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(Theme.danger, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                    .background(Theme.danger.opacity(0.2), in: RoundedRectangle(cornerRadius: 4))
                    .padding(3)
            }
            if !loose.isEmpty {
                LooseBricksView(bricks: loose)
            }
            if isTarget && piece == nil {
                Circle().fill(Theme.accent).frame(width: 14, height: 14)
            }
            if let piece {
                // Sits on the bottom edge; a tall stack rises above the square.
                Color.clear.overlay(alignment: .bottom) { PieceView(piece: piece) }
            }
            if isSelected {
                Rectangle().strokeBorder(Theme.accent, lineWidth: 3)
            } else if isTarget && piece != nil {
                Rectangle().strokeBorder(Theme.danger, lineWidth: 3)
            }
        }
    }

    private var fill: Color {
        switch terrain {
        case .wall: return Theme.wall
        case .gap: return Theme.gap
        case .floor: return (square.row + square.col).isMultiple(of: 2) ? Theme.squareLight : Theme.squareDark
        }
    }

    private var accessibilityText: String {
        var parts: [String] = [square.name]
        switch terrain {
        case .wall: parts.append("wall")
        case .gap: parts.append("gap")
        case .floor: break
        }
        if let piece {
            let owner = piece.side == .player ? "your" : "enemy"
            let bricks = piece.stack.isEmpty ? "no bricks" : piece.stack.map(\.title).joined(separator: ", ")
            parts.append("\(owner) \(piece.base.displayName), \(bricks)")
        }
        if !loose.isEmpty { parts.append("\(loose.count) loose bricks") }
        if isTarget { parts.append("can move here") }
        if isThreatened { parts.append("under threat") }
        return parts.joined(separator: ", ")
    }
}

/// A base plate with its bricks stacked on top. Taller stacks rise above the square.
private struct PieceView: View {
    let piece: Piece

    var body: some View {
        VStack(spacing: 1) {
            HStack(spacing: 6) {
                ForEach(0..<2, id: \.self) { _ in
                    UnevenRoundedRectangle(topLeadingRadius: 2, topTrailingRadius: 2)
                        .fill(piece.stack.first?.color ?? baseColor)
                        .frame(width: 7, height: 3)
                }
            }
            .padding(.bottom, -1)
            ForEach(Array(piece.stack.enumerated()), id: \.offset) { _, brick in
                RoundedRectangle(cornerRadius: 2)
                    .fill(brick.color)
                    .overlay(alignment: .bottom) { Rectangle().fill(.black.opacity(0.25)).frame(height: 2) }
                    .frame(width: 26, height: 8)
            }
            Text(piece.base.letter)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(piece.side == .player ? Color(hex: 0x1A1F26) : Color(hex: 0xFF8A8A))
                .frame(width: 34, height: 14)
                .background(baseColor, in: RoundedRectangle(cornerRadius: 4))
                .overlay {
                    if piece.side == .enemy {
                        RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.danger, lineWidth: 1.5)
                    }
                }
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
        .padding(.bottom, 5)
    }

    private var baseColor: Color { piece.side == .player ? Theme.playerBase : Theme.enemyBase }
}

private struct LooseBricksView: View {
    let bricks: [BrickKind]

    var body: some View {
        ZStack {
            ForEach(Array(bricks.prefix(3).enumerated()), id: \.offset) { index, brick in
                RoundedRectangle(cornerRadius: 2)
                    .fill(brick.color)
                    .frame(width: 14, height: 7)
                    .rotationEffect(.degrees(Double(index * 37 - 20)))
                    .offset(x: CGFloat(index * 6 - 6), y: CGFloat(index * 5 - 2))
            }
        }
    }
}
