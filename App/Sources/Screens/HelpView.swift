import SwiftUI
import GameCore

/// How to play, plus answers to common questions. Opened from the home screen and the battle menu.
/// Keep the wording in step with the rules in docs/functional-spec.md, section 4.
struct HelpView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    basics
                    pieces
                    bricks
                    run
                    questions
                }
                .padding(20)
            }
            .background(Theme.background)
            .navigationTitle("How to play")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .foregroundStyle(Theme.text)
        .tint(Theme.accent)
        .preferredColorScheme(.dark)
    }

    private var basics: some View {
        HelpSection(title: "The basics") {
            HelpStep(number: 1, title: "Take the enemy King", text: "Or capture every other enemy piece. If your own King is taken, the run is over.")
            HelpStep(number: 2, title: "Move one piece, then End turn", text: "Tap a piece to see where it can go, then tap a square. Yellow dots are free squares and red outlines are captures. Undo takes the move back until you press End turn.")
            HelpStep(number: 3, title: "Watch the red warnings", text: "A dashed red square means the enemy can hit that piece of yours. The squares update after your move, so check them before you press End turn. Letters and numbers on the edge name each square, like F2.")
            HelpStep(number: 4, title: "Collect the bricks", text: "A captured piece shatters, and its bricks land around it. End a move on loose bricks to snap them on, up to \(Piece.maxStack) per piece. The enemy can take them too.")
        }
    }

    private var pieces: some View {
        HelpSection(title: "How pieces move") {
            Text("The picture on each piece shows what it is, and it moves as in chess.")
                .font(.subheadline).foregroundStyle(Theme.muted)
            ForEach(BaseKind.allCases, id: \.self) { base in
                HStack(spacing: 14) {
                    MoveDiagram(base: base)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(base.displayName).font(.headline)
                        Text(base.moveHelp).font(.subheadline).foregroundStyle(Theme.muted)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            Text("Black squares are gaps and pale squares are walls. Pieces can't stop on either one, and only Knights and Jetpacks can jump over them.")
                .font(.subheadline).foregroundStyle(Theme.muted)
        }
    }

    private var bricks: some View {
        HelpSection(title: "What bricks do") {
            // Plate joins the list once its effect is in the rules.
            ForEach(BrickKind.allCases.filter { $0 != .plate }, id: \.self) { brick in
                HStack(alignment: .top, spacing: 14) {
                    BrickView(brick: brick, width: 40)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(brick.title).font(.headline)
                        Text(brick.summary).font(.subheadline).foregroundStyle(Theme.muted)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            Text("A piece holds up to \(Piece.maxStack) bricks, and all of them work at once. A Jetpack does nothing for a King or a Knight, so put it on another piece.")
                .font(.subheadline).foregroundStyle(Theme.muted)
        }
    }

    private var run: some View {
        HelpSection(title: "Between boards") {
            Text("A run is \(Generator.boardCount) boards, each harder than the last. Boards 4 and 8 have a boss King with extra bricks. After each win you can:")
                .font(.subheadline).foregroundStyle(Theme.muted)
            HelpBullet("Pick 1 of 3 reward bricks and snap it onto a piece.")
            HelpBullet("Spend \(RunState.rerollCost) salvage to swap the 3 rewards. Each capture earns 1 salvage.")
            HelpBullet("Take bricks off one piece and put them on another.")
        }
    }

    private var questions: some View {
        HelpSection(title: "Questions") {
            ForEach(HelpQuestion.all) { item in
                DisclosureGroup {
                    Text(item.answer)
                        .font(.subheadline).foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 6)
                } label: {
                    Text(item.question)
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                        .multilineTextAlignment(.leading)
                        .padding(.vertical, 6)
                }
            }
        }
    }
}

struct HelpQuestion: Identifiable {
    let question: String
    let answer: String
    var id: String { question }

    static let all = [
        HelpQuestion(question: "Is there check or checkmate?",
                     answer: "No. Nothing stops you leaving your King in danger, and the enemy will take it. Look for a dashed red square around your King before you press End turn."),
        HelpQuestion(question: "Can I see what the enemy will do next?",
                     answer: "Yes. Open Settings and set Enemy preview to Full preview, and the line above the board names the move it's planning. It can still change its mind after you move. Threats only marks the pieces it can hit, and Off hides all warnings."),
        HelpQuestion(question: "Why didn't my capture work?",
                     answer: "The target probably had Armor, which breaks instead of the piece. Or your piece has Shield, which pushes the target back instead of taking it. Either way, your piece stays where it was. Attack again to finish the job."),
        HelpQuestion(question: "How do I take a King with a Shield piece?",
                     answer: "Pin it first. Shield only captures when the target has nowhere to go: the edge of the board, a wall, a gap or another piece behind it. Adding a Laser also works, because it hits the piece you just pushed."),
        HelpQuestion(question: "Does the order of bricks matter?",
                     answer: "Only for what you lose first. Magnets and Bombs knock off the top brick. Every brick works wherever it sits in the stack."),
        HelpQuestion(question: "Do lost pieces come back?",
                     answer: "Not during a run. Pieces that survive a board keep their bricks for the next one, so protecting them matters."),
        HelpQuestion(question: "What if I get stuck on a board?",
                     answer: "Open the menu and choose Restart board. It's free, but your run summary will show it. You can't restart after your King falls."),
        HelpQuestion(question: "Can I close the app in the middle of a run?",
                     answer: "Yes. The game saves after every move. Tap Continue run on the home screen to carry on. Deleting the app erases your run and your best score."),
        HelpQuestion(question: "How is my score worked out?",
                     answer: "300 for each board cleared, 20 for each capture, 50 for each brick in your tallest stack, and 1,000 for clearing all \(Generator.boardCount) boards."),
        HelpQuestion(question: "How much of the game is free?",
                     answer: "The first \(RunState.freeBoards) boards of every run. The full game carries on to board \(Generator.boardCount). It isn't on sale yet."),
        HelpQuestion(question: "Do I need the internet?",
                     answer: "No. Everything runs on your phone, with no account.")
    ]
}

// MARK: Parts

private struct HelpSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct HelpStep: View {
    let number: Int
    let title: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Text("\(number)")
                .font(.system(size: 17, weight: .semibold)) // Fixed, to fit the badge at any text size.
                .foregroundStyle(Color(hex: 0x1A1206))
                .frame(width: 30, height: 30)
                .background(Theme.accent, in: RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(text).font(.subheadline).foregroundStyle(Theme.muted)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct HelpBullet: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Circle().fill(Theme.accent).frame(width: 6, height: 6).offset(y: -3)
            Text(text).font(.subheadline)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A 5 by 5 patch of board showing where a piece can go, worked out by the real rules.
private struct MoveDiagram: View {
    let base: BaseKind
    private let center = Square(4, 4)

    var body: some View {
        var state = BoardState(pieces: [center: Piece(side: .player, base: base)])
        if base == .pawn {
            // Pawns only go diagonally to capture, so give this one something to take.
            for col in [3, 5] { state.pieces[Square(3, col)] = Piece(side: .enemy, base: .pawn) }
        }
        let targets = Set(Moves.legalTargets(from: center, in: state))
        return Grid(horizontalSpacing: 0, verticalSpacing: 0) {
            ForEach(2..<7, id: \.self) { row in
                GridRow {
                    ForEach(2..<7, id: \.self) { col in
                        cell(Square(row, col), isTarget: targets.contains(Square(row, col)),
                             isCapture: state.pieces[Square(row, col)]?.side == .enemy)
                    }
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .accessibilityHidden(true)
    }

    private func cell(_ square: Square, isTarget: Bool, isCapture: Bool) -> some View {
        Rectangle()
            .fill((square.row + square.col).isMultiple(of: 2) ? Theme.squareLight : Theme.squareDark)
            .frame(width: 18, height: 18)
            .overlay {
                if square == center {
                    PieceSymbol(base: base)
                        .fill(Color(hex: 0x1A1F26))
                        .frame(width: 15, height: 15)
                        .frame(width: 18, height: 18)
                        .background(Theme.playerBase, in: RoundedRectangle(cornerRadius: 3))
                } else if isTarget && isCapture {
                    Rectangle().strokeBorder(Theme.danger, lineWidth: 2)
                } else if isTarget {
                    Circle().fill(Theme.accent).frame(width: 7, height: 7)
                }
            }
    }
}

private extension BaseKind {
    var moveHelp: String {
        switch self {
        case .king: return "One square in any direction. Keep it safe."
        case .queen: return "Any distance in any direction."
        case .rook: return "Any distance in a straight line."
        case .bishop: return "Any distance diagonally."
        case .knight: return "An L-shaped jump, over anything in the way."
        case .pawn: return "One square forward. Captures diagonally forward."
        }
    }
}
