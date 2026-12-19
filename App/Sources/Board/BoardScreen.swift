import SwiftUI
import GameCore

/// The battle screen. See docs/functional-spec.md, section 7.2.
/// The board is drawn with SwiftUI for now; SpriteKit comes with the polish step.
struct BoardScreen: View {
    let session: GameSession
    @State private var confirmsRestart = false
    @State private var showsHelp = false
    @State private var showsSettings = false
    @AppStorage(PreferenceKey.enemyPreview) private var preview = EnemyPreview.standard
    @AppStorage(PreferenceKey.haptics) private var haptics = true

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: 12) {
                header
                if preview != .off { intentBanner }
                BoardGrid(session: session, threatened: threatened)
                    .layoutPriority(1) // Full-width board first; the info panel takes what is left.
                infoPanel
                actions
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)

            if session.board.outcome != .ongoing {
                outcomeOverlay
                    .accessibilityElement(children: .contain)
                    .accessibilityAddTraits(.isModal) // Keeps VoiceOver off the board behind it.
            }
        }
        .foregroundStyle(Theme.text)
        .sheet(isPresented: $showsHelp) { HelpView() }
        .sheet(isPresented: $showsSettings) { SettingsView() }
        .sensoryFeedback(trigger: session.moveCount) { _, _ in haptics ? .impact(weight: .light) : nil }
        .sensoryFeedback(trigger: session.captureCount) { _, _ in haptics ? .impact(weight: .heavy) : nil }
    }

    private var threatened: Set<Square> { preview == .off ? [] : session.threatened }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(session.boardCaption).font(.caption.weight(.semibold)).foregroundStyle(Theme.muted)
                Text("Board \(session.run.boardNumber) of \(Generator.boardCount)").font(.title2.bold())
            }
            Spacer()
            Menu {
                Button("How to play", systemImage: "questionmark.circle") { showsHelp = true }
                Button("Settings", systemImage: "gearshape") { showsSettings = true }
                Button("Restart board", systemImage: "arrow.counterclockwise") { confirmsRestart = true }
                    .disabled(!session.canRestart)
                Button("Save and quit", systemImage: "house") { session.goHome() }
            } label: {
                Image(systemName: "line.3.horizontal")
                    .font(.title3)
                    .frame(width: 44, height: 44)
                    .background(Theme.raised, in: RoundedRectangle(cornerRadius: 12))
            }
            .accessibilityLabel("Menu")
        }
        .confirmationDialog("Restart this board?", isPresented: $confirmsRestart, titleVisibility: .visible) {
            Button("Restart board", role: .destructive) { session.restartBoard() }
        } message: {
            Text("It costs nothing, but your run summary will show it.")
        }
    }

    private var intentBanner: some View {
        let text = session.bannerText(naming: preview == .full)
        let isAlert = !threatened.isEmpty
        return HStack(alignment: .top, spacing: 10) {
            Circle().fill(isAlert ? Theme.danger : Theme.muted).frame(width: 10, height: 10).padding(.top, 4)
            Text(text)
                .font(.subheadline)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .background(isAlert ? Color(hex: 0x2A1C22) : Theme.panel, in: RoundedRectangle(cornerRadius: 12))
        .animation(.default, value: text)
    }

    @ViewBuilder
    private var infoPanel: some View {
        VStack(alignment: .leading, spacing: 5) {
            if let piece = session.selectedPiece {
                HStack(spacing: 8) {
                    PieceSymbol(base: piece.base)
                        .fill(piece.side == .player ? Theme.playerBase : Color(hex: 0xFF8A8A))
                        .frame(width: 22, height: 22)
                        .accessibilityHidden(true)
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
                        Text(brick.title).font(.footnote.bold()).frame(width: 56, alignment: .leading)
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
                Text("Undo").font(.headline).frame(width: 120).frame(minHeight: 52)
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
        }
    }

    /// A board is won by taking the enemy King, or every other enemy piece.
    private var wonText: String {
        let kingStands = session.board.pieces.values.contains { $0.side == .enemy && $0.base == .king }
        return kingStands ? "The enemy King has nobody left to fight for it." : "The enemy King shattered into bricks."
    }

    private var outcomeOverlay: some View {
        let won = session.board.outcome == .playerWon
        return VStack(spacing: 16) {
            Text(won ? "Board cleared!" : "Your King fell")
                .font(.largeTitle.bold())
            Text(won ? wonText : "The enemy broke through, and the run is over.")
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
            Button(won ? "Continue" : "See run summary") { session.finishBoard() }
                .buttonStyle(.primaryAction)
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
    let threatened: Set<Square>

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
                            isThreatened: threatened.contains(square)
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
            if isThreatened { Theme.danger.opacity(0.35) }
            if !loose.isEmpty {
                LooseBricksView(bricks: loose)
            }
            if isTarget && piece == nil {
                Circle().fill(Theme.accent).frame(width: 14, height: 14)
            }
            if let piece {
                // Sits on the bottom edge; a tall stack rises above the square.
                Color.clear.overlay(alignment: .bottom) { PieceView(piece: piece, fitsSquare: true) }
            }
            if isThreatened {
                // On top of the piece, which would otherwise hide most of it.
                Rectangle().strokeBorder(Theme.danger, style: StrokeStyle(lineWidth: 2.5, dash: [6, 4]))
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
