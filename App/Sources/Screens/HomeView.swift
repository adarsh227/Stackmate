import SwiftUI
import GameCore

/// See docs/functional-spec.md, section 7.1.
struct HomeView: View {
    let session: GameSession
    @State private var confirmsAbandon = false
    @State private var showsHelp = false
    @State private var showsSettings = false
    @AppStorage("hasSeenHelp") private var hasSeenHelp = false

    var body: some View {
        VStack(spacing: 14) {
            Spacer()
            PieceView(piece: Piece(side: .player, base: .rook, stack: [.armor, .laser, .shield, .jetpack]), scale: 3)
                .fixedSize()
                .accessibilityHidden(true)
            Text("Stackmate")
                .font(.system(size: 44, weight: .bold, design: .rounded))
            Text("Chess pieces you build, break and rebuild.")
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
            Spacer()
            if session.profile.bestScore > 0 {
                Text("Best score \(session.profile.bestScore.formatted()) · \(session.profile.bestBoard) of \(Generator.boardCount) boards")
                    .font(.subheadline).foregroundStyle(Theme.muted)
            }
            if session.hasRunInProgress {
                Button("Continue run · Board \(session.run.boardNumber) of \(Generator.boardCount)") { session.continueRun() }
                    .buttonStyle(.primaryAction)
                Button("New run") { confirmsAbandon = true }
                    .buttonStyle(.secondaryAction)
            } else {
                Button("New run") { session.newRun() }
                    .buttonStyle(.primaryAction)
            }
            HStack(spacing: 12) {
                Button("How to play") { showsHelp = true }
                Button("Settings") { showsSettings = true }
            }
            .buttonStyle(.secondaryAction)
            #if DEBUG
            DebugUnlockToggle(entitlements: session.entitlements)
            #endif
            Text("Plays fully offline. No account needed.")
                .font(.footnote).foregroundStyle(Theme.muted)
        }
        .padding(24)
        .sheet(isPresented: $showsHelp) { HelpView() }
        .sheet(isPresented: $showsSettings) { SettingsView() }
        .onAppear {
            // Opens by itself once, the first time the app runs.
            guard !hasSeenHelp else { return }
            hasSeenHelp = true
            showsHelp = true
        }
        .confirmationDialog("Abandon current run?", isPresented: $confirmsAbandon, titleVisibility: .visible) {
            Button("Abandon and start a new run", role: .destructive) { session.newRun() }
        } message: {
            Text("Your run on board \(session.run.boardNumber) will be lost.")
        }
    }
}
