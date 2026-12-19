import SwiftUI

/// How much the enemy gives away about its next move.
enum EnemyPreview: String, CaseIterable {
    case full, threats, off

    static let standard = EnemyPreview.threats

    var title: String {
        switch self {
        case .full: return "Full preview"
        case .threats: return "Threats only"
        case .off: return "Off"
        }
    }

    var summary: String {
        switch self {
        case .full: return "Names the move the enemy is planning, and marks your pieces it can hit."
        case .threats: return "Marks your pieces the enemy can hit, but not what it plans to do."
        case .off: return "No warnings. Read the board yourself."
        }
    }
}

/// Where each choice is kept in UserDefaults.
enum PreferenceKey {
    static let enemyPreview = "enemyPreview"
    static let haptics = "haptics"
}
