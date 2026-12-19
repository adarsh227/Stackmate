import Testing
@testable import GameCore

/// A board with both kings far away, so tests don't end the game by accident.
func board(_ extra: [Square: Piece], turn: Side = .player) -> BoardState {
    var pieces: [Square: Piece] = [
        Square(7, 7): Piece(side: .player, base: .king),
        Square(0, 7): Piece(side: .enemy, base: .king)
    ]
    for (square, piece) in extra { pieces[square] = piece }
    return BoardState(pieces: pieces, turn: turn)
}

@Test func plainCaptureRemovesTargetAndMovesAttacker() throws {
    let state = board([
        Square(6, 0): Piece(side: .player, base: .rook),
        Square(2, 0): Piece(side: .enemy, base: .pawn),
        Square(3, 3): Piece(side: .enemy, base: .rook)
    ])
    let (after, events) = try Rules.apply(from: Square(6, 0), to: Square(2, 0), in: state)
    #expect(after.pieces[Square(2, 0)]?.base == .rook)
    #expect(after.pieces[Square(2, 0)]?.side == .player)
    #expect(after.pieces[Square(6, 0)] == nil)
    #expect(after.turn == .enemy)
    #expect(events.contains(.moved(from: Square(6, 0), to: Square(2, 0))))
}

@Test func capturedBricksShatterOntoNeighbouringSquares() throws {
    let state = board([
        Square(6, 0): Piece(side: .player, base: .rook),
        Square(2, 0): Piece(side: .enemy, base: .pawn, stack: [.laser, .shield]),
        Square(3, 3): Piece(side: .enemy, base: .rook)
    ])
    let (after, _) = try Rules.apply(from: Square(6, 0), to: Square(2, 0), in: state)
    let loose = after.looseBricks.values.flatMap { $0 }
    #expect(loose.sorted { $0.rawValue < $1.rawValue } == [.laser, .shield])
    #expect(after.looseBricks[Square(2, 0)] == nil)
    #expect(after.pieces[Square(2, 0)]?.stack.isEmpty == true)
}

@Test func movingOntoLooseBricksPicksThemUp() throws {
    var state = board([Square(6, 0): Piece(side: .player, base: .rook), Square(3, 3): Piece(side: .enemy, base: .rook)])
    state.looseBricks[Square(4, 0)] = [.armor, .jetpack]
    let (after, events) = try Rules.apply(from: Square(6, 0), to: Square(4, 0), in: state)
    #expect(after.pieces[Square(4, 0)]?.stack == [.armor, .jetpack])
    #expect(after.looseBricks[Square(4, 0)] == nil)
    #expect(events.contains(.pickedUp([.armor, .jetpack], at: Square(4, 0))))
}

@Test func pickUpStopsAtFiveBricks() throws {
    var state = board([
        Square(6, 0): Piece(side: .player, base: .rook, stack: [.armor, .armor, .armor, .armor]),
        Square(3, 3): Piece(side: .enemy, base: .rook)
    ])
    state.looseBricks[Square(4, 0)] = [.laser, .shield]
    let (after, _) = try Rules.apply(from: Square(6, 0), to: Square(4, 0), in: state)
    #expect(after.pieces[Square(4, 0)]?.stack.count == 5)
    #expect(after.looseBricks[Square(4, 0)] == [.shield])
}

@Test func armorAbsorbsACaptureAndAttackerStaysPut() throws {
    let state = board([
        Square(6, 0): Piece(side: .player, base: .rook),
        Square(2, 0): Piece(side: .enemy, base: .pawn, stack: [.armor]),
        Square(3, 3): Piece(side: .enemy, base: .rook)
    ])
    let (after, events) = try Rules.apply(from: Square(6, 0), to: Square(2, 0), in: state)
    #expect(after.pieces[Square(2, 0)]?.side == .enemy)
    #expect(after.pieces[Square(2, 0)]?.stack.isEmpty == true)
    #expect(after.pieces[Square(6, 0)]?.base == .rook)
    #expect(events.contains(.armorAbsorbed(at: Square(2, 0))))
}

@Test func shieldPushesTargetBackInsteadOfCapturing() throws {
    let state = board([
        Square(6, 0): Piece(side: .player, base: .rook, stack: [.shield]),
        Square(3, 0): Piece(side: .enemy, base: .pawn),
        Square(3, 3): Piece(side: .enemy, base: .rook)
    ])
    let (after, events) = try Rules.apply(from: Square(6, 0), to: Square(3, 0), in: state)
    #expect(after.pieces[Square(2, 0)]?.base == .pawn)
    #expect(after.pieces[Square(3, 0)] == nil)
    #expect(after.pieces[Square(6, 0)]?.base == .rook)
    #expect(events.contains(.pushed(from: Square(3, 0), to: Square(2, 0))))
}

@Test func shieldCapturesWhenTargetCannotBePushed() throws {
    var state = board([
        Square(6, 0): Piece(side: .player, base: .rook, stack: [.shield]),
        Square(3, 0): Piece(side: .enemy, base: .pawn),
        Square(3, 3): Piece(side: .enemy, base: .rook)
    ])
    state.terrain[2][0] = .wall
    let (after, _) = try Rules.apply(from: Square(6, 0), to: Square(3, 0), in: state)
    #expect(after.pieces[Square(3, 0)]?.side == .player)
}

@Test func anchorCannotBePushed() throws {
    let state = board([
        Square(6, 0): Piece(side: .player, base: .rook, stack: [.shield]),
        Square(3, 0): Piece(side: .enemy, base: .pawn, stack: [.anchor]),
        Square(3, 3): Piece(side: .enemy, base: .rook)
    ])
    let (after, _) = try Rules.apply(from: Square(6, 0), to: Square(3, 0), in: state)
    #expect(after.pieces[Square(3, 0)]?.side == .player)
}

@Test func laserAlsoHitsTheSquareBehind() throws {
    let state = board([
        Square(6, 0): Piece(side: .player, base: .rook, stack: [.laser]),
        Square(3, 0): Piece(side: .enemy, base: .pawn),
        Square(2, 0): Piece(side: .enemy, base: .knight),
        Square(3, 3): Piece(side: .enemy, base: .rook)
    ])
    let (after, events) = try Rules.apply(from: Square(6, 0), to: Square(3, 0), in: state)
    #expect(after.pieces[Square(3, 0)]?.side == .player)
    #expect(after.pieces[Square(2, 0)] == nil)
    #expect(events.contains(.laserHit(at: Square(2, 0))))
}

@Test func bombDamagesNeighboursWhenCaptured() throws {
    let state = board([
        Square(6, 0): Piece(side: .player, base: .king, stack: []),
        Square(5, 1): Piece(side: .enemy, base: .pawn, stack: [.bomb]),
        Square(4, 2): Piece(side: .player, base: .rook, stack: [.armor, .laser]),
        Square(3, 3): Piece(side: .enemy, base: .rook)
    ])
    // Remove the default player king so the king at 6,0 is the only one.
    var s = state
    s.pieces[Square(7, 7)] = nil
    let (after, events) = try Rules.apply(from: Square(6, 0), to: Square(5, 1), in: s)
    #expect(after.pieces[Square(4, 2)]?.stack == [.laser])
    #expect(events.contains { if case .bombExploded = $0 { return true } else { return false } })
}

@Test func magnetPullsTopBrickFromAdjacentEnemy() throws {
    let state = board([
        Square(6, 3): Piece(side: .player, base: .queen, stack: [.magnet]),
        Square(5, 4): Piece(side: .enemy, base: .pawn, stack: [.laser, .armor]),
        Square(3, 3): Piece(side: .enemy, base: .rook)
    ])
    let (after, _) = try Rules.apply(from: Square(6, 3), to: Square(6, 2), in: state)
    #expect(after.pieces[Square(6, 2)]?.stack == [.laser, .magnet])
    #expect(after.pieces[Square(5, 4)]?.stack == [.armor])
}

@Test func jetpackRookHopsOverOneBlocker() {
    let state = board([
        Square(6, 0): Piece(side: .player, base: .rook, stack: [.jetpack]),
        Square(4, 0): Piece(side: .player, base: .pawn)
    ])
    let targets = Set(Moves.legalTargets(from: Square(6, 0), in: state))
    #expect(targets.contains(Square(3, 0)))
    #expect(!targets.contains(Square(4, 0)))
}

@Test func jetpackPawnHopsOverWall() {
    var state = board([Square(6, 3): Piece(side: .player, base: .pawn, stack: [.jetpack])])
    state.terrain[5][3] = .wall
    #expect(Moves.legalTargets(from: Square(6, 3), in: state).contains(Square(4, 3)))
}

@Test func capturingEnemyKingWins() throws {
    let state = board([Square(1, 7): Piece(side: .player, base: .rook), Square(3, 3): Piece(side: .enemy, base: .rook)])
    let (after, events) = try Rules.apply(from: Square(1, 7), to: Square(0, 7), in: state)
    #expect(after.outcome == .playerWon)
    #expect(events.last == .gameOver(.playerWon))
}

@Test func losingYourKingLoses() throws {
    let state = board([Square(6, 7): Piece(side: .enemy, base: .rook), Square(3, 3): Piece(side: .player, base: .rook)], turn: .enemy)
    let (after, _) = try Rules.apply(from: Square(6, 7), to: Square(7, 7), in: state)
    #expect(after.outcome == .enemyWon)
}

@Test func cannotMoveOpponentsPiece() {
    let state = board([Square(3, 3): Piece(side: .enemy, base: .rook)])
    #expect(throws: RulesError.notYourPiece) {
        try Rules.apply(from: Square(3, 3), to: Square(3, 4), in: state)
    }
}

@Test func cannotMakeIllegalMove() {
    let state = board([Square(6, 0): Piece(side: .player, base: .rook), Square(3, 3): Piece(side: .enemy, base: .rook)])
    #expect(throws: RulesError.illegalMove) {
        try Rules.apply(from: Square(6, 0), to: Square(5, 1), in: state)
    }
}

// The How to play screen promises these.

@Test func shieldWithLaserTakesTheKingItPushed() throws {
    var state = BoardState(pieces: [
        Square(4, 4): Piece(side: .player, base: .rook, stack: [.shield, .laser]),
        Square(7, 7): Piece(side: .player, base: .king),
        Square(2, 4): Piece(side: .enemy, base: .king),
        Square(0, 0): Piece(side: .enemy, base: .pawn)
    ])
    let (next, _) = try Rules.apply(from: Square(4, 4), to: Square(2, 4), in: state)
    #expect(next.outcome == .playerWon)

    // Shield alone only pushes it.
    state.pieces[Square(4, 4)]?.stack = [.shield]
    let (pushed, _) = try Rules.apply(from: Square(4, 4), to: Square(2, 4), in: state)
    #expect(pushed.pieces[Square(1, 4)]?.base == .king)
    #expect(pushed.pieces[Square(4, 4)]?.base == .rook)
}

@Test func jetpackDoesNothingForKingsAndKnights() {
    for base in [BaseKind.king, .knight] {
        func targets(_ stack: [BrickKind]) -> [Square] {
            var state = BoardState(pieces: [Square(4, 4): Piece(side: .player, base: base, stack: stack)])
            state.terrain[3][4] = .wall
            return Moves.legalTargets(from: Square(4, 4), in: state)
        }
        #expect(targets([.jetpack]) == targets([]))
    }
}

@Test func aKingMayMoveIntoDanger() {
    let state = BoardState(pieces: [
        Square(7, 0): Piece(side: .player, base: .king),
        Square(0, 1): Piece(side: .enemy, base: .rook)
    ])
    #expect(Moves.legalTargets(from: Square(7, 0), in: state).contains(Square(7, 1)))
}
