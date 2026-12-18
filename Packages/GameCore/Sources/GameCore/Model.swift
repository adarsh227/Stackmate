// Core game model. No UI imports allowed in this package.
// See docs/architecture.md, section 5.

public enum BaseKind: String, Codable, Sendable, CaseIterable {
    case king, queen, rook, bishop, knight, pawn
}

public enum BrickKind: String, Codable, Sendable, CaseIterable {
    case shield, laser, armor, jetpack, magnet, bomb, anchor, plate
}

public enum Side: String, Codable, Sendable {
    case player, enemy
}

public enum Terrain: String, Codable, Sendable {
    case floor, wall, gap
}

public struct Square: Hashable, Codable, Sendable {
    public var row: Int
    public var col: Int

    public init(_ row: Int, _ col: Int) {
        self.row = row
        self.col = col
    }

    public var isOnBoard: Bool { (0..<8).contains(row) && (0..<8).contains(col) }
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
}

public struct BoardState: Codable, Sendable {
    public var terrain: [[Terrain]]
    public var pieces: [Square: Piece]
    public var looseBricks: [Square: [BrickKind]]
    public var turn: Side

    public init(pieces: [Square: Piece] = [:], turn: Side = .player) {
        self.terrain = Array(repeating: Array(repeating: .floor, count: 8), count: 8)
        self.pieces = pieces
        self.looseBricks = [:]
        self.turn = turn
    }

    public func terrain(at square: Square) -> Terrain { terrain[square.row][square.col] }
}
