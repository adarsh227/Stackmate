import SwiftUI
import GameCore

/// Between boards: pick a reward and rearrange bricks. See docs/functional-spec.md, section 7.3.
struct BuildScreen: View {
    let session: GameSession

    /// A brick waiting to be put on a piece. Its text form is what drag and drop carries.
    private enum Held: Equatable {
        case reward(Int), tray(Int)

        var dragText: String {
            switch self {
            case .reward(let i): "reward:\(i)"
            case .tray(let i): "tray:\(i)"
            }
        }

        init?(dragText: String) {
            let parts = dragText.split(separator: ":")
            guard parts.count == 2, let index = Int(parts[1]) else { return nil }
            switch parts[0] {
            case "reward": self = .reward(index)
            case "tray": self = .tray(index)
            default: return nil
            }
        }
    }

    @State private var held: Held?
    @State private var selectedPiece: Int?
    @State private var confirmsNext = false

    private var run: RunState { session.run }

    var body: some View {
        VStack(spacing: 12) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    rewardCards
                    rerollRow
                    squadPanel
                    if !run.tray.isEmpty { trayPanel }
                    detailPanel
                }
                .padding(.horizontal, 16)
            }
            Button(run.boardNumber + 1 == Generator.boardCount ? "Next board · Final boss" : "Next board") {
                if run.tray.isEmpty && run.rewardTaken { session.nextBoard() } else { confirmsNext = true }
            }
            .buttonStyle(.primaryAction)
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: session.snapCount)
        .animation(.spring(duration: 0.25), value: run)
        .confirmationDialog("Go to the next board?", isPresented: $confirmsNext, titleVisibility: .visible) {
            Button("Go anyway", role: .destructive) { session.nextBoard() }
        } message: {
            Text(nextWarning)
        }
    }

    private var nextWarning: String {
        var parts: [String] = []
        if !run.rewardTaken { parts.append("You haven't picked a reward brick.") }
        if !run.tray.isEmpty {
            parts.append(run.tray.count == 1 ? "The brick in your holding tray will be lost."
                                             : "The \(run.tray.count) bricks in your holding tray will be lost.")
        }
        return parts.joined(separator: " ")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("BOARD \(run.boardNumber) CLEARED · +\(run.boardSalvage) SALVAGE")
                    .font(.caption.weight(.semibold)).foregroundStyle(Theme.muted)
                Spacer()
                Button { session.goHome() } label: {
                    Image(systemName: "house").frame(width: 44, height: 44)
                        .background(Theme.raised, in: RoundedRectangle(cornerRadius: 12))
                }
                .accessibilityLabel("Save and quit")
            }
            Text("Build your squad").font(.title.bold())
            Text(hint).font(.subheadline).foregroundStyle(held == nil ? Theme.muted : Theme.accent)
        }
    }

    private var hint: String {
        if held != nil { return "Now tap the piece to snap it onto." }
        return run.rewardTaken ? "Reward attached. Rearrange bricks, or go to the next board."
                               : "Pick one reward brick, then tap a piece or drag it there."
    }

    // MARK: Rewards

    private var rewardCards: some View {
        HStack(alignment: .top, spacing: 10) {
            ForEach(Array(run.rewards.enumerated()), id: \.offset) { index, brick in
                let item = Held.reward(index)
                Button { held = held == item ? nil : item } label: {
                    VStack(spacing: 8) {
                        BrickView(brick: brick)
                        Text(brick.title).font(.headline)
                        Text(brick.summary).font(.caption).foregroundStyle(Theme.muted)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 14).padding(.horizontal, 6)
                    .frame(maxWidth: .infinity, minHeight: 150, maxHeight: .infinity)
                    .background(Theme.panel, in: RoundedRectangle(cornerRadius: 16))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16)
                            .strokeBorder(held == item ? Theme.accent : Theme.raised, lineWidth: 2)
                    }
                }
                .buttonStyle(.plain)
                .draggable(item.dragText) { BrickView(brick: brick) }
                .accessibilityAddTraits(held == item ? .isSelected : [])
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .disabled(run.rewardTaken)
        .opacity(run.rewardTaken ? 0.35 : 1)
    }

    private var rerollRow: some View {
        HStack {
            Text("Salvage: \(run.salvage)").font(.subheadline.weight(.semibold))
            Spacer()
            Button { held = nil; session.reroll() } label: {
                Label("Reroll · \(RunState.rerollCost) salvage", systemImage: "arrow.triangle.2.circlepath")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14).frame(minHeight: 44)
                    .background(Theme.raised, in: RoundedRectangle(cornerRadius: 12))
            }
            .disabled(!run.canReroll)
            .opacity(run.canReroll ? 1 : 0.45)
        }
    }

    // MARK: Squad

    private var squadPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Your squad").font(.headline)
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(Array(run.squad.enumerated()), id: \.offset) { index, piece in
                    pieceColumn(piece, at: index)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 16))
    }

    private func pieceColumn(_ piece: Piece, at index: Int) -> some View {
        let canTake = held != nil && piece.roomLeft > 0
        return Button { tapPiece(index) } label: {
            VStack(spacing: 6) {
                if canTake {
                    // Shows where the brick will snap on.
                    RoundedRectangle(cornerRadius: 3)
                        .strokeBorder(Theme.accent, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                        .frame(width: 39, height: 12)
                }
                PieceView(piece: piece, scale: 1.5).fixedSize()
                Text(piece.base.displayName).font(.caption).foregroundStyle(Theme.muted)
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            // Room for a full stack of five, so the panel never jumps.
            .frame(maxWidth: .infinity, minHeight: 148, alignment: .bottom)
            .padding(.bottom, 6)
            .background(selectedPiece == index ? Theme.raised : .clear, in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .dropDestination(for: String.self) { items, _ in
            guard let text = items.first, let item = Held(dragText: text), piece.roomLeft > 0 else { return false }
            attach(item, to: index)
            return true
        }
        .accessibilityLabel("\(piece.base.displayName), \(piece.stack.isEmpty ? "no bricks" : piece.stack.map(\.title).joined(separator: ", "))")
        .accessibilityHint(canTake ? "Attaches the brick" : "Shows its bricks")
    }

    private func tapPiece(_ index: Int) {
        if let held, run.squad[index].roomLeft > 0 {
            attach(held, to: index)
        } else {
            selectedPiece = selectedPiece == index ? nil : index
        }
    }

    private func attach(_ item: Held, to piece: Int) {
        switch item {
        case .reward(let index): session.attachReward(index, to: piece)
        case .tray(let index): session.attachFromTray(index, to: piece)
        }
        held = nil
        selectedPiece = piece
    }

    // MARK: Tray and details

    private var trayPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Holding tray").font(.headline)
            Text("Put these back on a piece, or they are lost.").font(.footnote).foregroundStyle(Theme.muted)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 74), spacing: 8)], spacing: 8) {
                ForEach(Array(run.tray.enumerated()), id: \.offset) { index, brick in
                    let item = Held.tray(index)
                    Button { held = held == item ? nil : item } label: {
                        VStack(spacing: 5) {
                            BrickView(brick: brick, width: 34)
                            Text(brick.title).font(.caption.weight(.semibold))
                        }
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .background(Theme.raised, in: RoundedRectangle(cornerRadius: 10))
                        .overlay {
                            RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(held == item ? Theme.accent : .clear, lineWidth: 2)
                        }
                    }
                    .buttonStyle(.plain)
                    .draggable(item.dragText) { BrickView(brick: brick) }
                    .accessibilityAddTraits(held == item ? .isSelected : [])
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 16))
    }

    @ViewBuilder
    private var detailPanel: some View {
        if let index = selectedPiece, run.squad.indices.contains(index) {
            let piece = run.squad[index]
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("\(piece.base.displayName) · \(piece.stack.count) of \(Piece.maxStack) bricks").font(.headline)
                    Spacer()
                    if !piece.stack.isEmpty {
                        Button("Break apart") { held = nil; session.breakApart(index) }
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.danger)
                            .frame(minHeight: 44)
                    }
                }
                if piece.stack.isEmpty {
                    Text("No bricks on this piece.").font(.footnote).foregroundStyle(Theme.muted)
                }
                ForEach(Array(piece.stack.enumerated()), id: \.offset) { brickIndex, brick in
                    HStack(spacing: 10) {
                        BrickView(brick: brick, width: 26)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(brick.title).font(.subheadline.bold())
                            Text(brick.summary).font(.caption).foregroundStyle(Theme.muted)
                        }
                        Spacer(minLength: 4)
                        Button { held = nil; session.removeBrick(brickIndex, from: index) } label: {
                            Image(systemName: "minus.circle").font(.title3).frame(width: 44, height: 44)
                        }
                        .accessibilityLabel("Take off \(brick.title)")
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 16))
        } else {
            Text("Tap a piece to see its bricks, take them off, or break it apart.")
                .font(.footnote).foregroundStyle(Theme.muted)
        }
    }
}
