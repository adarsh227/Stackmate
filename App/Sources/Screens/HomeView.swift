import SwiftUI

/// Placeholder home screen. See docs/functional-spec.md, section 7.1.
struct HomeView: View {
    @State private var session = GameSession.demo()
    @State private var showBoard = false

    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            Text("Stackmate")
                .font(.system(size: 44, weight: .bold, design: .rounded))
            Text("Chess pieces you build, break and rebuild.")
                .foregroundStyle(.secondary)
            Spacer()
            Button("Play demo board") { showBoard = true }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            Text("Plays fully offline. No account needed.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(24)
        .fullScreenCover(isPresented: $showBoard) {
            BoardScreen(session: session)
        }
    }
}
