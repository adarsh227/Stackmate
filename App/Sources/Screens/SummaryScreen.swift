import SwiftUI
import GameCore

/// See docs/functional-spec.md, section 7.5. The "bricks unlocked" part comes with the brick
/// milestones; all 8 bricks are available from the start for now.
struct SummaryScreen: View {
    let session: GameSession

    private var run: RunState { session.run }

    var body: some View {
        VStack(spacing: 14) {
            Spacer()
            Text(run.end == .victory ? "RUN COMPLETE" : "RUN OVER")
                .font(.caption.weight(.semibold)).foregroundStyle(Theme.muted)
            Text(title).font(.title.bold()).multilineTextAlignment(.center)
            if session.isNewBest {
                Text("New best score!").font(.headline).foregroundStyle(Theme.accent)
            }
            VStack(spacing: 14) {
                row("Boards cleared", "\(run.stats.boardsCleared)")
                row("Pieces captured", "\(run.stats.captures)")
                row("Tallest stack", run.stats.tallestStack == 1 ? "1 brick" : "\(run.stats.tallestStack) bricks")
                if run.stats.restarts > 0 { row("Board restarts", "\(run.stats.restarts)") }
                Divider().overlay(Theme.raised)
                row("Score", run.score.formatted())
                row("Best score", session.profile.bestScore.formatted())
            }
            .padding(18)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 16))
            Spacer()
            Button("New run") { session.newRun() }.buttonStyle(.primaryAction)
            Button("Home") { session.goHome() }.buttonStyle(.secondaryAction)
        }
        .padding(24)
    }

    private var title: String {
        switch run.end {
        case .victory: "You cleared all \(Generator.boardCount) boards!"
        case .freeBoardsDone: "You cleared the \(RunState.freeBoards) free boards"
        case .kingFell, nil: "Your King fell on board \(run.boardNumber)"
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).foregroundStyle(Theme.muted)
            Spacer()
            Text(value).bold().monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}
