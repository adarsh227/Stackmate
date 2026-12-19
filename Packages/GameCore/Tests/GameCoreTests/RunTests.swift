import Testing
@testable import GameCore

private let pool = BrickKind.allCases

/// A run whose current board is replaced by one the player wins in a single move.
private func wonRun(seed: UInt64 = 7, unlocked: Bool = true, boards: Int = 1) throws -> RunState {
    var run = RunState(seed: seed)
    for n in 1...boards {
        try winBoard(&run)
        try run.finishBoard(isFullGameUnlocked: unlocked, pool: pool)
        if n < boards { try run.startNextBoard() }
    }
    return run
}

/// Swaps in a tiny board: the queen takes the enemy King. The rook and its bricks survive.
private func winBoard(_ run: inout RunState) throws {
    run.setBoardForTesting(BoardState(pieces: [
        Square(7, 4): Piece(side: .player, base: .king),
        Square(4, 0): Piece(side: .player, base: .queen, stack: [.magnet]),
        Square(7, 0): Piece(side: .player, base: .rook, stack: [.armor, .laser]),
        Square(0, 0): Piece(side: .enemy, base: .king),
        Square(1, 7): Piece(side: .enemy, base: .pawn)
    ]))
    try run.play(Move(from: Square(4, 0), to: Square(0, 0)))
}

@Suite struct GeneratorTests {
    @Test func rngIsStable() {
        // Published SplitMix64 output for seed 0. If this changes, every saved seed changes.
        var rng = SeededRNG(seed: 0)
        #expect(rng.next() == 0xE220_A839_7B1D_CDAF)
        #expect(rng.next() == 0x6E78_9E6A_A1B9_65F4)
    }

    @Test func sameSeedGivesSameBoards() {
        for seed: UInt64 in [1, 42, .max] {
            let a = RunState(seed: seed), b = RunState(seed: seed)
            #expect(a == b)
            for index in 0..<8 {
                #expect(Generator.board(seed: seed, index: index, squad: a.squad)
                        == Generator.board(seed: seed, index: index, squad: b.squad))
            }
        }
        #expect(RunState(seed: 1).board != RunState(seed: 2).board)
    }

    @Test func difficultyRises() {
        for (easier, harder) in zip(Generator.difficulties, Generator.difficulties.dropFirst()) {
            #expect(harder.enemies >= easier.enemies)
            #expect(harder.bricks > easier.bricks)
            #expect(harder.tallestStack >= easier.tallestStack)
            #expect(harder.terrain > easier.terrain)
        }
    }

    /// One case per board and block of seeds, so they run in parallel.
    @Test(arguments: 0..<8, [0..<20, 20..<40, 40..<60] as [Range<UInt64>])
    func boardsMatchTheirDifficultyAndAreFair(index: Int, seeds: Range<UInt64>) {
        let difficulty = Generator.difficulties[index]
        for seed in seeds {
            let squad = RunState(seed: seed).squad
            let board = Generator.board(seed: seed, index: index, squad: squad)
            let others = board.pieces.values.filter { $0.side == .enemy && $0.base != .king }
            #expect(others.count == difficulty.enemies)
            #expect(others.reduce(0) { $0 + $1.stack.count } == difficulty.bricks)
            #expect(board.terrain.flatMap { $0 }.filter { $0 != .floor }.count == difficulty.terrain)
            #expect(Generator.floorIsConnected(board))
            #expect(Generator.isFairOpening(board), "seed \(seed) board \(index + 1)")
            // The whole squad is on the bottom two rows, and nobody stands on a wall or gap.
            let mine = board.squares(of: .player)
            #expect(mine.count == squad.count)
            #expect(mine.allSatisfy { $0.row >= 6 })
            #expect(board.pieces.keys.allSatisfy { board.terrain(at: $0) == .floor })
        }
    }

    @Test func bossesHaveMoreBricksThanTheBoardsAroundThem() {
        func kingHeight(_ index: Int) -> Int { Generator.difficulties[index].kingStack.count }
        #expect(kingHeight(3) > kingHeight(2) && kingHeight(3) > kingHeight(4))
        #expect(kingHeight(7) == Piece.maxStack)
        #expect((0..<8).filter(Generator.isBossBoard) == [3, 7])
    }

    @Test func rewardsAreDifferentAndComeFromThePool() {
        var rng = SeededRNG(seed: 3)
        for _ in 0..<50 {
            let rewards = Generator.rewards(from: [.armor, .bomb, .laser, .shield, .plate], using: &rng)
            #expect(Set(rewards).count == 3)
            #expect(Set(rewards).isSubset(of: [.armor, .bomb, .laser, .shield]))
        }
    }
}

@Suite struct RunTests {
    @Test func startsWithTheFivePieceSquad() {
        let run = RunState(seed: 5)
        #expect(run.squad.map(\.base) == [.king, .pawn, .knight, .rook, .queen])
        #expect(run.squad.allSatisfy { $0.stack.count <= 1 })
        #expect(run.phase == .battle && run.boardNumber == 1)
    }

    @Test func capturesEarnSalvageAndScore() throws {
        var run = RunState(seed: 5)
        try winBoard(&run)
        #expect(run.salvage == 1 && run.stats.captures == 1)
    }

    @Test func survivorsKeepTheirBricksAndLostPiecesStayLost() throws {
        var run = try wonRun()
        #expect(run.phase == .build)
        #expect(run.squad.map(\.base) == [.king, .rook, .queen])
        #expect(run.squad[1].stack == [.armor, .laser])
        try run.startNextBoard()
        #expect(run.boardNumber == 2 && run.phase == .battle)
        let mine = run.board.pieces.values.filter { $0.side == .player }
        #expect(mine.count == 3)
        #expect(mine.contains { $0.base == .rook && $0.stack == [.armor, .laser] })
    }

    @Test func losingTheKingEndsTheRun() throws {
        var run = RunState(seed: 5)
        run.setBoardForTesting(BoardState(pieces: [
            Square(7, 4): Piece(side: .player, base: .king),
            Square(0, 4): Piece(side: .enemy, base: .rook),
            Square(0, 0): Piece(side: .enemy, base: .king)
        ], turn: .enemy))
        try run.play(Move(from: Square(0, 4), to: Square(7, 4)))
        try run.finishBoard(isFullGameUnlocked: true, pool: pool)
        #expect(run.phase == .summary && run.end == .kingFell && run.stats.boardsCleared == 0)
    }

    @Test func cannotFinishAnUndecidedBoard() {
        var run = RunState(seed: 5)
        #expect(throws: RunError.boardNotFinished) { try run.finishBoard(isFullGameUnlocked: true, pool: pool) }
    }

    @Test func freeRunsStopAfterBoardThree() throws {
        var run = try wonRun(unlocked: false, boards: 3)
        #expect(run.phase == .paywall)
        var unlocked = run
        try unlocked.continueAfterUnlock(pool: pool)
        #expect(unlocked.phase == .build && unlocked.rewards.count == 3)
        try run.declineUnlock()
        #expect(run.phase == .summary && run.end == .freeBoardsDone && run.stats.boardsCleared == 3)
    }

    @Test func fullRunsEndInVictoryAfterBoardEight() throws {
        let three = try wonRun(boards: 3)
        #expect(three.phase == .build)
        let run = try wonRun(boards: 8)
        #expect(run.phase == .summary && run.end == .victory && run.stats.boardsCleared == 8)
        #expect(run.score == 8 * 300 + 8 * 20 + 2 * 50 + 1_000)
    }

    @Test func onlyOneRewardCanBeTaken() throws {
        var run = try wonRun()
        let reward = run.rewards[1]
        try run.attachReward(1, toPiece: 0)
        #expect(run.squad[0].stack == [reward])
        #expect(throws: RunError.rewardAlreadyTaken) { try run.attachReward(0, toPiece: 0) }
        #expect(!run.canReroll)
    }

    @Test func rerollCostsSalvage() throws {
        var run = try wonRun(boards: 2)
        #expect(run.salvage == RunState.rerollCost)
        try run.reroll(pool: pool)
        #expect(run.salvage == 0 && run.rewards.count == 3)
        #expect(throws: RunError.notEnoughSalvage) { try run.reroll(pool: pool) }
    }

    @Test func bricksMoveThroughTheTray() throws {
        var run = try wonRun()
        try run.breakApart(piece: 1)
        #expect(run.squad[1].stack.isEmpty && run.tray == [.armor, .laser])
        #expect(throws: RunError.trayNotEmpty) { try run.startNextBoard() }
        try run.attachFromTray(1, toPiece: 0)
        try run.removeBrick(0, fromPiece: 2)
        #expect(run.squad[0].stack == [.laser] && run.tray == [.armor, .magnet])
        try run.startNextBoard(discardingTray: true)
        #expect(run.tray.isEmpty && run.phase == .battle)
    }

    @Test func stacksStopAtFive() throws {
        var run = try wonRun()
        run.setSquadForTesting([Piece(side: .player, base: .king, stack: [.armor, .armor, .armor, .armor, .armor])])
        #expect(throws: RunError.stackIsFull) { try run.attachReward(0, toPiece: 0) }
        #expect(!run.rewardTaken)
    }

    @Test func restartPutsTheBoardBackAndMarksTheRun() throws {
        var run = RunState(seed: 9)
        let start = run.board
        let move = try #require(Moves.allMoves(for: .player, in: start).first)
        try run.play(Move(from: move.from, to: move.to))
        try run.restartBoard()
        #expect(run.board == start && run.stats.restarts == 1 && run.salvage == 0)
        try run.restartBoard()
        #expect(run.stats.restarts == 2)
    }
}
