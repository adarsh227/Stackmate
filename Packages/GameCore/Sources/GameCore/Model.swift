// Core game model. No UI imports allowed in this package.
// See docs/architecture.md, section 5.

public enum BaseKind: String, Codable, Sendable, CaseIterable {
    case king, queen, rook, bishop, knight, pawn

    /// Base value used by the AI's scoring.
    public var value: Double {
        switch self {
        case .king: return 100
        case .queen: return 9
        case .rook: return 5
        case .bishop: return 3
        case .knight: return 3
        case .pawn: return 1
        }
    }

    public var letter: String {
        switch self {
        case .king: return "K"
        case .queen: return "Q"
        case .rook: return "R"
        case .bishop: return "B"
        case .knight: return "N"
        case .pawn: return "P"
        }
    }
}

public enum BrickKind: String, Codable, Sendable, CaseIterable {
    case shield, laser, armor, jetpack, magnet, bomb, anchor, plate

    /// Extra value a brick adds to its piece, used by the AI's scoring.
    public var value: Double {
        switch self {
        case .armor: return 1.5
        case .shield, .laser: return 1.2
        case .jetpack, .magnet, .bomb: return 1.0
        case .anchor, .plate: return 0.6
        }
    }
}

public enum Side: String, Codable, Sendable {
    case player, enemy

    public var opponent: Side { self == .player ? .enemy : .player }
}

public enum Terrain: String, Codable, Sendable {
    case floor, wall, gap
}

public struct Square: Hashable, Codable, Sendable, Comparable {
    public var row: Int
    public var col: Int

    public init(_ row: Int, _ col: Int) {
        self.row = row
        self.col = col
    }

    public var isOnBoard: Bool { (0..<8).contains(row) && (0..<8).contains(col) }

    public func offset(_ dr: Int, _ dc: Int) -> Square { Square(row + dr, col + dc) }

    /// The 8 surrounding squares that are on the board.
    public var neighbors: [Square] {
        var result: [Square] = []
        for dr in -1...1 {
            for dc in -1...1 where !(dr == 0 && dc == 0) {
                let s = offset(dr, dc)
                if s.isOnBoard { result.append(s) }
            }
        }
        return result
    }

    /// Chess-style name, for example "D2" (column letter, row 1 at the player's side).
    public var name: String {
        let letters = Array("ABCDEFGH")
        return "\(letters[col])\(8 - row)"
    }

    public static func < (lhs: Square, rhs: Square) -> Bool {
        (lhs.row, lhs.col) < (rhs.row, rhs.col)
    }

    /// 0...63 on the board, row by row.
    var index: Int { row * 8 + col }

    /// Hashes one number instead of two. The AI looks squares up millions of times.
    public func hash(into hasher: inout Hasher) { hasher.combine(index) }
}

public struct Piece: Codable, Sendable, Equatable {
    public static let maxStack = 5

    public var side: Side
    public var base: BaseKind
    /// Index 0 is the top brick.
    public var stack: [BrickKind]

    public init(side: Side, base: BaseKind, stack: [BrickKind] = []) {
        self.side = side
        self.base = base
        self.stack = Array(stack.prefix(Piece.maxStack))
    }

    public func has(_ brick: BrickKind) -> Bool { stack.contains(brick) }

    public var roomLeft: Int { Piece.maxStack - stack.count }

    /// Removes the topmost copy of a brick. Returns false if the piece doesn't have it.
    @discardableResult
    public mutating func remove(_ brick: BrickKind) -> Bool {
        guard let index = stack.firstIndex(of: brick) else { return false }
        stack.remove(at: index)
        return true
    }
}

public enum Outcome: String, Codable, Sendable {
    case ongoing, playerWon, enemyWon
}

public struct BoardState: Codable, Sendable, Equatable {
    public var terrain: [[Terrain]]
    public var pieces: [Square: Piece]
    public var looseBricks: [Square: [BrickKind]]
    public var turn: Side
    public var outcome: Outcome

    public init(pieces: [Square: Piece] = [:], turn: Side = .player) {
        self.terrain = Array(repeating: Array(repeating: .floor, count: 8), count: 8)
        self.pieces = pieces
        self.looseBricks = [:]
        self.turn = turn
        self.outcome = .ongoing
    }

    public func terrain(at square: Square) -> Terrain { terrain[square.row][square.col] }

    /// Squares holding pieces of one side, in a fixed order so results are deterministic.
    public func squares(of side: Side) -> [Square] {
        pieces.filter { $0.value.side == side }.map(\.key).sorted()
    }
}
