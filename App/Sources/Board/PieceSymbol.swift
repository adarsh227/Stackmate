import SwiftUI
import GameCore

/// A chunky chess-piece silhouette, filled with the current foreground style.
/// Drawn here rather than with the Unicode chess characters, which can turn into emoji.
struct PieceSymbol: Shape {
    let base: BaseKind

    func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        return Self.paths[base, default: Path()].applying(
            CGAffineTransform(translationX: rect.midX - side / 2, y: rect.midY - side / 2)
                .scaledBy(x: side / 100, y: side / 100)
        )
    }

    /// Each drawing fills a 100 by 100 square, with y pointing down.
    private static let paths: [BaseKind: Path] = [
        .king: king, .queen: queen, .rook: rook, .bishop: bishop, .knight: knight, .pawn: pawn
    ]

    private static var king: Path {
        box(44, 0, 12, 30, 3)
            .union(box(34, 8, 32, 12, 3))
            .union(Path { p in
                // Two lobes that meet under the cross.
                p.move(to: CGPoint(x: 32, y: 70))
                p.addCurve(to: CGPoint(x: 50, y: 34), control1: CGPoint(x: -8, y: 36), control2: CGPoint(x: 30, y: 12))
                p.addCurve(to: CGPoint(x: 68, y: 70), control1: CGPoint(x: 70, y: 12), control2: CGPoint(x: 108, y: 36))
                p.closeSubpath()
            })
            .union(foot(top: 75))
    }

    private static var queen: Path {
        let tips: [(x: CGFloat, y: CGFloat)] = [(10, 26), (30, 13), (50, 8), (70, 13), (90, 26)]
        let crown = Path { p in
            p.move(to: CGPoint(x: 28, y: 70))
            for (i, tip) in tips.enumerated() {
                p.addLine(to: CGPoint(x: tip.x, y: tip.y))
                if i < tips.count - 1 {
                    let x = (tip.x + tips[i + 1].x) / 2
                    p.addLine(to: CGPoint(x: 50 + (x - 50) * 0.85, y: 46))
                }
            }
            p.addLine(to: CGPoint(x: 72, y: 70))
            p.closeSubpath()
        }
        return tips.reduce(crown) { $0.union(dot($1.x, $1.y, 8)) }.union(foot(top: 75))
    }

    private static var rook: Path {
        box(18, 6, 64, 30, 4)
            .subtracting(box(34, 0, 9, 18, 1))
            .subtracting(box(57, 0, 9, 18, 1))
            .union(body(top: 34, topWidth: 42, bottomWidth: 52))
            .union(foot(top: 75))
    }

    private static var bishop: Path {
        dot(50, 8, 8)
            .union(Path { p in
                p.move(to: CGPoint(x: 50, y: 10))
                p.addCurve(to: CGPoint(x: 66, y: 62), control1: CGPoint(x: 76, y: 26), control2: CGPoint(x: 86, y: 48))
                p.addLine(to: CGPoint(x: 34, y: 62))
                p.addCurve(to: CGPoint(x: 50, y: 10), control1: CGPoint(x: 14, y: 48), control2: CGPoint(x: 24, y: 26))
                p.closeSubpath()
            })
            .subtracting(box(-4, -15, 8, 30, 2).applying(
                CGAffineTransform(translationX: 62, y: 28).rotated(by: .pi / 5)))
            .union(body(top: 58, topWidth: 32, bottomWidth: 46))
            .union(foot(top: 75))
    }

    private static var knight: Path {
        Path { p in
            p.move(to: CGPoint(x: 78, y: 80))
            p.addCurve(to: CGPoint(x: 56, y: 12), control1: CGPoint(x: 88, y: 46), control2: CGPoint(x: 80, y: 18))
            p.addLine(to: CGPoint(x: 46, y: 1))
            p.addLine(to: CGPoint(x: 40, y: 14))
            p.addCurve(to: CGPoint(x: 13, y: 48), control1: CGPoint(x: 28, y: 20), control2: CGPoint(x: 22, y: 34))
            p.addCurve(to: CGPoint(x: 25, y: 63), control1: CGPoint(x: 8, y: 58), control2: CGPoint(x: 14, y: 66))
            p.addCurve(to: CGPoint(x: 50, y: 51), control1: CGPoint(x: 34, y: 60), control2: CGPoint(x: 38, y: 53))
            p.addCurve(to: CGPoint(x: 26, y: 80), control1: CGPoint(x: 50, y: 64), control2: CGPoint(x: 30, y: 66))
            p.closeSubpath()
        }
        .subtracting(dot(42, 30, 5))
        .union(foot(top: 75))
    }

    private static var pawn: Path {
        dot(50, 28, 19)
            .union(box(28, 45, 44, 10, 5))
            .union(body(top: 50, topWidth: 26, bottomWidth: 50))
            .union(foot(top: 75))
    }

    // MARK: Parts

    private static func box(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ radius: CGFloat) -> Path {
        Path(roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerRadius: radius)
    }

    private static func dot(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
    }

    private static func foot(top: CGFloat) -> Path { box(14, top, 72, 100 - top - 3, 7) }

    /// The part between the head and the foot, wider at the bottom.
    private static func body(top: CGFloat, topWidth: CGFloat, bottomWidth: CGFloat) -> Path {
        Path { p in
            p.move(to: CGPoint(x: 50 - topWidth / 2, y: top))
            p.addLine(to: CGPoint(x: 50 + topWidth / 2, y: top))
            p.addLine(to: CGPoint(x: 50 + bottomWidth / 2, y: 80))
            p.addLine(to: CGPoint(x: 50 - bottomWidth / 2, y: 80))
            p.closeSubpath()
        }
    }
}
