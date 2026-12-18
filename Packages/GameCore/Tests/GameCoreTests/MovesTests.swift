import Testing
@testable import GameCore

@Test func rookOnEmptyBoardHas14Moves() {
    let start = Square(4, 4)
    let state = BoardState(pieces: [start: Piece(side: .player, base: .rook)])
    #expect(Moves.legalTargets(from: start, in: state).count == 14)
}

@Test func rookStopsAtWallAndCapturesEnemy() {
    let start = Square(7, 0)
    var state = BoardState(pieces: [
        start: Piece(side: .player, base: .rook),
        Square(7, 3): Piece(side: .enemy, base: .pawn)
    ])
    state.terrain[5][0] = .wall
    let targets = Set(Moves.legalTargets(from: start, in: state))
    #expect(targets == [Square(6, 0), Square(7, 1), Square(7, 2), Square(7, 3)])
}

@Test func knightJumpsFromCorner() {
    let start = Square(7, 7)
    let state = BoardState(pieces: [start: Piece(side: .player, base: .knight)])
    #expect(Set(Moves.legalTargets(from: start, in: state)) == [Square(5, 6), Square(6, 5)])
}

@Test func playerPawnMovesUpAndCapturesDiagonally() {
    let start = Square(6, 3)
    let state = BoardState(pieces: [
        start: Piece(side: .player, base: .pawn),
        Square(5, 4): Piece(side: .enemy, base: .pawn)
    ])
    #expect(Set(Moves.legalTargets(from: start, in: state)) == [Square(5, 3), Square(5, 4)])
}

@Test func stackIsCappedAtFive() {
    let piece = Piece(side: .player, base: .rook, stack: Array(repeating: .armor, count: 8))
    #expect(piece.stack.count == Piece.maxStack)
}
