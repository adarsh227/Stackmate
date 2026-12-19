// Seeded boards, starting squads and rewards. See docs/functional-spec.md, section 5.

public enum Generator {
    public static let boardCount = 8

    /// Bricks that can be handed out. Plate is left out until its effect exists in the rules.
    public static let playableBricks: [BrickKind] = BrickKind.allCases.filter { $0 != .plate }

    /// How hard one board is. Every number rises (or holds) from one board to the next.
    public struct Difficulty: Sendable, Equatable {
        /// Enemy pieces besides the King.
        public let enemies: Int
        /// Bricks shared out between those pieces.
        public let bricks: Int
        public let tallestStack: Int
        /// Wall and gap squares.
        public let terrain: Int
        let bases: [BaseKind]
        public let kingStack: [BrickKind]
        /// How well the enemy plays this board.
        public let skill: AISkill
    }

    public static let difficulties: [Difficulty] = [
        Difficulty(enemies: 3, bricks: 1, tallestStack: 1, terrain: 2,
                   bases: [.pawn, .pawn, .knight], kingStack: [],
                   skill: AISkill(depth: 1, aggression: 0.3, awareness: 0.2)),
        Difficulty(enemies: 4, bricks: 2, tallestStack: 1, terrain: 3,
                   bases: [.pawn, .pawn, .knight, .bishop], kingStack: [],
                   skill: AISkill(depth: 1, aggression: 0.5, awareness: 0.4)),
        Difficulty(enemies: 4, bricks: 3, tallestStack: 2, terrain: 4,
                   bases: [.pawn, .knight, .bishop, .rook], kingStack: [.armor],
                   skill: AISkill(depth: 1, aggression: 0.7, awareness: 0.6)),
        Difficulty(enemies: 5, bricks: 4, tallestStack: 2, terrain: 5,
                   bases: [.pawn, .pawn, .knight, .bishop, .rook], kingStack: [.armor, .armor, .shield],
                   skill: AISkill(depth: 1, aggression: 0.9, awareness: 0.8)),
        Difficulty(enemies: 5, bricks: 5, tallestStack: 3, terrain: 6,
                   bases: [.pawn, .knight, .bishop, .rook], kingStack: [.armor],
                   skill: AISkill(depth: 2, aggression: 1.0, awareness: 0.8)),
        Difficulty(enemies: 6, bricks: 6, tallestStack: 3, terrain: 7,
                   bases: [.pawn, .knight, .bishop, .rook], kingStack: [.armor, .shield],
                   skill: AISkill(depth: 2, aggression: 1.1, awareness: 1)),
        Difficulty(enemies: 6, bricks: 8, tallestStack: 4, terrain: 8,
                   bases: [.pawn, .knight, .bishop, .rook, .rook], kingStack: [.armor, .laser],
                   skill: AISkill(depth: 3, aggression: 1.2, awareness: 1)),
        Difficulty(enemies: 7, bricks: 10, tallestStack: 4, terrain: 9,
                   bases: [.pawn, .knight, .bishop, .rook, .queen], kingStack: [.armor, .armor, .armor, .shield, .laser],
                   skill: AISkill(depth: 3, aggression: 1.5, awareness: 1))
    ]

    /// Boards 4 and 8 have a boss King.
    public static func isBossBoard(_ index: Int) -> Bool { index == 3 || index == 7 }

    // MARK: Squad and rewards

    /// King, Pawn, Knight, Rook and Queen, each with 0 or 1 bricks.
    public static func startingSquad(using rng: inout SeededRNG) -> [Piece] {
        [BaseKind.king, .pawn, .knight, .rook, .queen].map { base in
            Piece(side: .player, base: base, stack: rng.int(below: 2) == 0 ? [] : [rng.pick(playableBricks)])
        }
    }

    /// Three different bricks from the unlocked pool (fewer if the pool is smaller).
    public static func rewards(from pool: [BrickKind], using rng: inout SeededRNG) -> [BrickKind] {
        let usable = playableBricks.filter(pool.contains)
        return Array(rng.shuffled(usable.isEmpty ? playableBricks : usable).prefix(3))
    }

    // MARK: Boards

    /// Builds board `index` (0...7). The same seed, index and squad always give the same board.
    public static func board(seed: UInt64, index: Int, squad: [Piece]) -> BoardState {
        let difficulty = difficulties[index]
        var rng = SeededRNG(seed: seed, stream: UInt64(index))
        let army = enemies(for: difficulty, using: &rng)

        // Re-deal positions until the opening is fair, so nobody can capture anything on turn one.
        var board = layout(army: army, squad: squad, terrain: difficulty.terrain, using: &rng)
        for _ in 0..<300 where !isFairOpening(board) {
            board = layout(army: army, squad: squad, terrain: difficulty.terrain, using: &rng)
        }
        return board
    }

    static func enemies(for difficulty: Difficulty, using rng: inout SeededRNG) -> [Piece] {
        var army = (0..<difficulty.enemies).map { _ in Piece(side: .enemy, base: rng.pick(difficulty.bases)) }
        for _ in 0..<difficulty.bricks {
            let open = army.indices.filter { army[$0].stack.count < difficulty.tallestStack }
            guard !open.isEmpty else { break }
            army[rng.pick(open)].stack.insert(rng.pick(playableBricks), at: 0)
        }
        return [Piece(side: .enemy, base: .king, stack: difficulty.kingStack)] + army
    }

    static func layout(army: [Piece], squad: [Piece], terrain: Int, using rng: inout SeededRNG) -> BoardState {
        var board = BoardState()
        place(army, kingRow: 0, pawnRow: 2, in: &board, using: &rng)
        place(squad, kingRow: 7, pawnRow: 6, in: &board, using: &rng)

        let middle = (2...5).flatMap { row in (0..<8).map { Square(row, $0) } }
        var left = terrain
        for square in rng.shuffled(middle) where left > 0 && board.pieces[square] == nil {
            board.terrain[square.row][square.col] = rng.int(below: 2) == 0 ? .wall : .gap
            if floorIsConnected(board) {
                left -= 1
            } else {
                board.terrain[square.row][square.col] = .floor
            }
        }
        return board
    }

    /// Pawns go on the pawn row, the King near the middle of the back row, and the rest on the
    /// back two rows.
    private static func place(_ pieces: [Piece], kingRow: Int, pawnRow: Int,
                              in board: inout BoardState, using rng: inout SeededRNG) {
        let secondRow = kingRow == 0 ? 1 : 6
        for piece in pieces.filter({ $0.base == .king }) + pieces.filter({ $0.base != .king }) {
            let candidates: [Square]
            switch piece.base {
            case .king: candidates = (2...5).map { Square(kingRow, $0) }
            case .pawn: candidates = (0..<8).map { Square(pawnRow, $0) }
            default: candidates = [kingRow, secondRow].flatMap { row in (0..<8).map { Square(row, $0) } }
            }
            let free = candidates.filter { board.pieces[$0] == nil }
            if !free.isEmpty { board.pieces[rng.pick(free)] = piece }
        }
    }

    static func isFairOpening(_ board: BoardState) -> Bool {
        for side in [Side.player, .enemy] {
            let captures = Moves.allMoves(for: side, in: board).contains { board.pieces[$0.to] != nil }
            if captures { return false }
        }
        return true
    }

    /// True if every floor square can be reached from every other in single orthogonal steps.
    static func floorIsConnected(_ board: BoardState) -> Bool {
        let floor = (0..<8).flatMap { row in (0..<8).map { Square(row, $0) } }
            .filter { board.terrain(at: $0) == .floor }
        guard let start = floor.first else { return false }
        var seen: Set<Square> = [start]
        var queue = [start]
        while let square = queue.popLast() {
            for (dr, dc) in Moves.straight {
                let next = square.offset(dr, dc)
                if next.isOnBoard, board.terrain(at: next) == .floor, seen.insert(next).inserted {
                    queue.append(next)
                }
            }
        }
        return seen.count == floor.count
    }
}
