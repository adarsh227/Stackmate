import SwiftUI
import GameCore

/// Shows the home screen, or the screen for whichever phase the run is in.
struct RootView: View {
    @State private var session = GameSession()

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            if !session.isPlaying {
                HomeView(session: session)
            } else {
                switch session.run.phase {
                case .battle: BoardScreen(session: session)
                case .build: BuildScreen(session: session)
                case .paywall: PaywallScreen(session: session)
                case .summary: SummaryScreen(session: session)
                }
            }
        }
        .foregroundStyle(Theme.text)
        .preferredColorScheme(.dark)
        .animation(.default, value: session.isPlaying)
        .animation(.default, value: session.run.phase)
    }
}
