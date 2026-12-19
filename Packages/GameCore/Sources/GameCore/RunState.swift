// One run: up to 8 boards with a build phase in between.
// See docs/functional-spec.md, sections 5 and 7.3 to 7.5.

public enum RunPhase: String, Codable, Sendable {
    /// Playing a board.
    case battle
    /// Between boards, changing the squad.
    case build
    /// A free player cleared the last free board.
    case paywall
    /// The run is over.
    case summary
}

public enum RunEnd: String, Codable, Sendable {
    case kingFell, victory, freeBoardsDone
}

public struct RunStats: Codable, Sendable, Equatable {
    public var boardsCleared = 0
    public var captures = 0
    public var tallestStack = 0
    /// Restarting a board is free, but the run is marked.
    public var restarts = 0

    public init() {}
}

public enum RunError: Error, Equatable {
    case wrongPhase
    case boardNotFinished
    case noSuchPiece
    case noSuchBrick
    case stackIsFull
    case rewardAlreadyTaken
    case notEnoughSalvage
    case trayNotEmpty
}

public struct RunState: Codable, Sendable, Equatable {
    public static let currentSchemaVersion = 1
    public static let freeBoards = 3
    public static let rerollCost = 2

    public var schemaVersion = RunState.currentSchemaVersion
    public let seed: UInt64
    /// 0...7
    public private(set) var boardIndex = 0
    public private(set) var phase = RunPhase.battle
    public private(set) var end: RunEnd?
    public private(set) var board: BoardState
    /// The player's pieces between boards. During a battle, the pieces on `board` are the live ones.
    public private(set) var squad: [Piece]
    public private(set) var salvage = 0
    /// Salvage earned on the board that was just played.
    public private(set) var boardSalvage = 0
    public private(set) var stats = RunStats()
    public private(set) var rng: SeededRNG

    // Build phase
    public private(set) var rewards: [BrickKind] = []
    public private(set) var rewardTaken = false
    /// Bricks taken off pieces. They must be attached or discarded before the next board.
    public private(set) var tray: [BrickKind] = []

    /// How the current board began, for Restart board.
    private var checkpoint: Checkpoint

    struct Checkpoint: Codable, Sendable, Equatable {
        var board: BoardState
        var salvage: Int
        var stats: RunStats
    }

    public init(seed: UInt64) {
        var rng = SeededRNG(seed: seed, stream: 1_000)
        let squad = Generator.startingSquad(using: &rng)
        let board = Generator.board(seed: seed, index: 0, squad: squad)
        self.seed = seed
        self.rng = rng
        self.squad = squad
        self.board = board
        checkpoint = Checkpoint(board: board, salvage: 0, stats: RunStats())
        stats.tallestStack = squad.map(\.stack.count).max() ?? 0
        checkpoint.stats = stats
    }

    public var boardNumber: Int { boardIndex + 1 }

    /// How well the enemy plays the current board.
    public var enemySkill: AISkill { Generator.difficulties[boardIndex].skill }

    public var score: Int {
        stats.boardsCleared * 300 + stats.captures * 20 + stats.tallestStack * 50 + (end == .victory ? 1_000 : 0)
    }

    // MARK: Battle

    /// Plays one move for whichever side's turn it is.
    @discardableResult
    public mutating func play(_ move: Move) throws -> [Event] {
        guard phase == .battle else { throw RunError.wrongPhase }
        let (next, events) = try Rules.apply(from: move.from, to: move.to, in: board)
        board = next
        for case .captured(let piece, _) in events where piece.side == .enemy {
            stats.captures += 1
            salvage += 1
            boardSalvage += 1
        }
        let tallest = board.pieces.values.filter { $0.side == .player }.map(\.stack.count).max() ?? 0
        stats.tallestStack = max(stats.tallestStack, tallest)
        return events
    }

    /// Puts the current board back to how it began. Not possible once the board is decided.
    public mutating func restartBoard() throws {
        guard phase == .battle, board.outcome == .ongoing else { throw RunError.wrongPhase }
        checkpoint.stats.restarts += 1
        board = checkpoint.board
        salvage = checkpoint.salvage
        stats = checkpoint.stats
        boardSalvage = 0
    }

    /// Moves on from a won or lost board.
    public mutating func finishBoard(isFullGameUnlocked: Bool, pool: [BrickKind]) throws {
        guard phase == .battle else { throw RunError.wrongPhase }
        switch board.outcome {
        case .ongoing:
            throw RunError.boardNotFinished
        case .enemyWon:
            finish(.kingFell)
        case .playerWon:
            stats.boardsCleared += 1
            squad = survivors()
            if boardNumber == Generator.boardCount {
                finish(.victory)
            } else if boardNumber >= RunState.freeBoards && !isFullGameUnlocked {
                phase = .paywall
            } else {
                startBuild(pool: pool)
            }
        }
    }

    /// The player's pieces still on the board, in a fixed order.
    private func survivors() -> [Piece] {
        let order: [BaseKind] = [.king, .pawn, .knight, .bishop, .rook, .queen]
        let alive = board.squares(of: .player).compactMap { board.pieces[$0] }
        return order.flatMap { base in alive.filter { $0.base == base } }
    }

    private mutating func finish(_ reason: RunEnd) {
        end = reason
        phase = .summary
    }

    // MARK: Paywall

    public mutating func continueAfterUnlock(pool: [BrickKind]) throws {
        guard phase == .paywall else { throw RunError.wrongPhase }
        startBuild(pool: pool)
    }

    public mutating func declineUnlock() throws {
        guard phase == .paywall else { throw RunError.wrongPhase }
        finish(.freeBoardsDone)
    }

    // MARK: Build phase

    private mutating func startBuild(pool: [BrickKind]) {
        phase = .build
        rewards = Generator.rewards(from: pool, using: &rng)
        rewardTaken = false
        tray = []
    }

    public var canReroll: Bool { phase == .build && !rewardTaken && salvage >= RunState.rerollCost }

    public mutating func reroll(pool: [BrickKind]) throws {
        guard phase == .build else { throw RunError.wrongPhase }
        guard !rewardTaken else { throw RunError.rewardAlreadyTaken }
        guard salvage >= RunState.rerollCost else { throw RunError.notEnoughSalvage }
        salvage -= RunState.rerollCost
        rewards = Generator.rewards(from: pool, using: &rng)
    }

    /// Snaps one of the three rewards onto a piece. Only one can be taken per board.
    public mutating func attachReward(_ index: Int, toPiece piece: Int) throws {
        guard phase == .build else { throw RunError.wrongPhase }
        guard !rewardTaken else { throw RunError.rewardAlreadyTaken }
        guard rewards.indices.contains(index) else { throw RunError.noSuchBrick }
        try attach(rewards[index], toPiece: piece)
        rewardTaken = true
    }

    public mutating func attachFromTray(_ index: Int, toPiece piece: Int) throws {
        guard phase == .build else { throw RunError.wrongPhase }
        guard tray.indices.contains(index) else { throw RunError.noSuchBrick }
        try attach(tray[index], toPiece: piece)
        tray.remove(at: index)
    }

    /// Takes one brick (0 is the top) off a piece and puts it in the holding tray.
    public mutating func removeBrick(_ index: Int, fromPiece piece: Int) throws {
        guard phase == .build else { throw RunError.wrongPhase }
        guard squad.indices.contains(piece) else { throw RunError.noSuchPiece }
        guard squad[piece].stack.indices.contains(index) else { throw RunError.noSuchBrick }
        tray.append(squad[piece].stack.remove(at: index))
    }

    /// Puts all of a piece's bricks in the holding tray.
    public mutating func breakApart(piece: Int) throws {
        guard phase == .build else { throw RunError.wrongPhase }
        guard squad.indices.contains(piece) else { throw RunError.noSuchPiece }
        tray += squad[piece].stack
        squad[piece].stack = []
    }

    public mutating func startNextBoard(discardingTray: Bool = false) throws {
        guard phase == .build else { throw RunError.wrongPhase }
        guard tray.isEmpty || discardingTray else { throw RunError.trayNotEmpty }
        tray = []
        rewards = []
        boardSalvage = 0
        boardIndex += 1
        board = Generator.board(seed: seed, index: boardIndex, squad: squad)
        checkpoint = Checkpoint(board: board, salvage: salvage, stats: stats)
        phase = .battle
    }

    private mutating func attach(_ brick: BrickKind, toPiece piece: Int) throws {
        guard squad.indices.contains(piece) else { throw RunError.noSuchPiece }
        guard squad[piece].roomLeft > 0 else { throw RunError.stackIsFull }
        squad[piece].stack.insert(brick, at: 0)
        stats.tallestStack = max(stats.tallestStack, squad[piece].stack.count)
    }
    // MARK: Test support (internal, so only visible to @testable imports)

    mutating func setBoardForTesting(_ board: BoardState) { self.board = board }
    mutating func setSquadForTesting(_ squad: [Piece]) { self.squad = squad }
}
