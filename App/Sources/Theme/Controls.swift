import SwiftUI
import GameCore

/// The yellow main button on each screen, and its quieter partner.
struct ActionButtonStyle: ButtonStyle {
    let isPrimary: Bool
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .foregroundStyle(isPrimary ? Color(hex: 0x1A1206) : Theme.text)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(isPrimary ? Theme.accent : Theme.raised, in: RoundedRectangle(cornerRadius: 14))
            .contentShape(Rectangle())
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.45)
    }
}

extension ButtonStyle where Self == ActionButtonStyle {
    static var primaryAction: ActionButtonStyle { ActionButtonStyle(isPrimary: true) }
    static var secondaryAction: ActionButtonStyle { ActionButtonStyle(isPrimary: false) }
}

/// One loose brick with its two studs.
struct BrickView: View {
    let brick: BrickKind
    var width: CGFloat = 48

    var body: some View {
        VStack(spacing: -1) {
            HStack(spacing: width * 0.22) {
                ForEach(0..<2, id: \.self) { _ in
                    UnevenRoundedRectangle(topLeadingRadius: 2, topTrailingRadius: 2)
                        .frame(width: width * 0.24, height: width * 0.1)
                }
            }
            RoundedRectangle(cornerRadius: width * 0.07)
                .frame(width: width, height: width * 0.34)
                .overlay(alignment: .bottom) { Rectangle().fill(.black.opacity(0.22)).frame(height: width * 0.07) }
                .clipShape(RoundedRectangle(cornerRadius: width * 0.07))
        }
        .foregroundStyle(brick.color)
        .accessibilityHidden(true)
    }
}

#if DEBUG
/// Stands in for a purchase until StoreKit is added. Not in release builds.
struct DebugUnlockToggle: View {
    let entitlements: Entitlements

    var body: some View {
        Toggle("Debug: full game unlocked", isOn: Binding(
            get: { entitlements.isFullGameUnlocked },
            set: { entitlements.setDebugUnlock($0) }
        ))
        .font(.footnote)
        .foregroundStyle(Theme.muted)
        .tint(Theme.accent)
    }
}
#endif
