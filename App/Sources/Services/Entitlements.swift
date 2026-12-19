import Foundation
import Observation

/// Whether the player owns the full game. StoreKit comes in a later step, so for now this is
/// always false in release builds and a switch in debug builds.
@MainActor
@Observable
final class Entitlements {
    private(set) var isFullGameUnlocked = false

    #if DEBUG
    private static let key = "debugFullGameUnlocked"

    init() { isFullGameUnlocked = UserDefaults.standard.bool(forKey: Self.key) }

    func setDebugUnlock(_ unlocked: Bool) {
        isFullGameUnlocked = unlocked
        UserDefaults.standard.set(unlocked, forKey: Self.key)
    }
    #endif
}
