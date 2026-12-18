import Testing
@testable import GameCore

@Test func aiTakesAFreeQueen() {
    let state = board([
        Square(2, 2): Piece(side: .enemy, base: .rook),
        Square(2, 6): Piece(side: .player, base: .queen),
        Square(5, 0): Piece(side: .player, base: .pawn)
    ], turn: .enemy)
    #expect(AI.bestMove(in: state) == Move(from: Square(2, 2), to: Square(2, 6)))
}

@Test func aiCapturesTheKingWhenItCan() {
    let state = board([
        Square(3, 7): Piece(side: .enemy, base: .rook),
        Square(2, 2): Piece(side: .player, base: .queen)
    ], turn: .enemy)
    #expect(AI.bestMove(in: state) == Move(from: Square(3, 7), to: Square(7, 7)))
}

@Test func aiAvoidsAPoisonedPawn() {
    // Taking the pawn on 4,4 would let the player's rook take the enemy queen back.
    let state = board([
        Square(4, 0): Piece(side: .enemy, base: .queen),
        Square(4, 4): Piece(side: .player, base: .pawn),
        Square(6, 4): Piece(side: .player, base: .rook)
    ], turn: .enemy)
    #expect(AI.bestMove(in: state) != Move(from: Square(4, 0), to: Square(4, 4)))
}

@Test func threatenedSquaresListsPlayerPiecesUnderAttack() {
    let state = board([
        Square(2, 2): Piece(side: .enemy, base: .rook),
        Square(2, 5): Piece(side: .player, base: .knight),
        Square(5, 0): Piece(side: .player, base: .pawn)
    ])
    #expect(AI.threatenedSquares(in: state) == [Square(2, 5)])
}

@Test func aiFinishesQuicklyOnAFullBoard() {
    let state = Boards.crossfire()
    var copy = state
    copy.turn = .enemy
    let clock = ContinuousClock()
    let elapsed = clock.measure { _ = AI.bestMove(in: copy) }
    #expect(elapsed < .seconds(2))
}
