import SwiftUI
import GameCore

/// Shown when a free player clears the last free board. Buying comes with the StoreKit step.
/// See docs/functional-spec.md, section 7.4.
struct PaywallScreen: View {
    let session: GameSession

    private let features = [
        "Full 8-board runs with bosses",
        "All 40 bricks to discover",
        "Daily challenge board",
        "Endless mode",
        "Every future update in v1.x"
    ]

    var body: some View {
        VStack(spacing: 14) {
            Spacer(minLength: 0)
            BrickView(brick: .jetpack, width: 96).padding(.bottom, 8)
            Text("You cleared the free boards!")
                .font(.title.bold()).multilineTextAlignment(.center)
            Text("Unlock the full game, once, forever.").foregroundStyle(Theme.muted)
            VStack(alignment: .leading, spacing: 14) {
                ForEach(features, id: \.self) { feature in
                    Label { Text(feature) } icon: {
                        Image(systemName: "checkmark").foregroundStyle(Theme.accent).fontWeight(.bold)
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 16))
            Spacer(minLength: 0)

            if session.entitlements.isFullGameUnlocked {
                Button("Continue to board \(session.run.boardNumber + 1)") { session.continueAfterUnlock() }
                    .buttonStyle(.primaryAction)
            } else {
                Button("Unlock full game · Coming soon") {}
                    .buttonStyle(.primaryAction).disabled(true)
                Button("Not now") { session.declineUnlock() }
                    .buttonStyle(.secondaryAction)
            }
            Button("Restore purchase") {}
                .font(.subheadline).frame(minHeight: 44).disabled(true)
                .foregroundStyle(Theme.muted)
            Text("One-time payment. No ads. No subscriptions.")
                .font(.footnote).foregroundStyle(Theme.muted)
            #if DEBUG
            DebugUnlockToggle(entitlements: session.entitlements)
            #endif
        }
        .padding(24)
    }
}
