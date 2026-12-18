import SwiftUI
import GameCore

enum Theme {
    static let background = Color(hex: 0x10161D)
    static let panel = Color(hex: 0x18212B)
    static let raised = Color(hex: 0x1E2A36)
    static let squareLight = Color(hex: 0x324456)
    static let squareDark = Color(hex: 0x2A3948)
    static let wall = Color(hex: 0x5A6B7D)
    static let gap = Color(hex: 0x0A0E13)
    static let accent = Color(hex: 0xF2B544)
    static let danger = Color(hex: 0xFF6B6B)
    static let text = Color(hex: 0xE9EEF3)
    static let muted = Color(hex: 0x9AA8B6)
    static let playerBase = Color(hex: 0xF4EBD9)
    static let enemyBase = Color(hex: 0x15161C)
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

extension BrickKind {
    var color: Color {
        switch self {
        case .shield: return Color(hex: 0x3DA5D9)
        case .laser: return Color(hex: 0xE4572E)
        case .armor: return Color(hex: 0xA7B1C2)
        case .jetpack: return Color(hex: 0xF2B544)
        case .magnet: return Color(hex: 0x9B5DE5)
        case .bomb: return Color(hex: 0x7FD8A8)
        case .anchor: return Color(hex: 0x8B5E3C)
        case .plate: return Color(hex: 0xEDEDED)
        }
    }

    var title: String { rawValue.capitalized }

    var summary: String {
        switch self {
        case .shield: return "Pushes the target back 1 instead of capturing"
        case .laser: return "Also hits the square behind the target"
        case .armor: return "Loses this brick instead of being captured"
        case .jetpack: return "Can hop over one piece, wall or gap"
        case .magnet: return "Pulls a brick off an adjacent enemy before moving"
        case .bomb: return "When captured, knocks a brick off nearby enemies"
        case .anchor: return "Can't be pushed or pulled"
        case .plate: return "Bridges a gap (coming soon)"
        }
    }
}
