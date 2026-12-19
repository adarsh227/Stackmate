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

@Test func scoreDoesNotDependOnPieceOrder() {
    let pieces = Boards.crossfire().pieces.sorted { $0.key < $1.key }
    // Different insertion orders and capacities lay the same dictionary out differently.
    let scores = (0..<200).map { shift -> Double in
        var state = BoardState()
        state.pieces.reserveCapacity(16 << (shift % 5))
        for i in pieces.indices {
            let (square, piece) = pieces[(i + shift) % pieces.count]
            state.pieces[square] = piece
        }
        let search = Search(side: .enemy, skill: .standard, positionsLeft: 1)
        return AI.evaluate(state, for: .enemy) * 1_000 + search.evaluate(state)
    }
    #expect(Set(scores).count == 1)
}

// MARK: Pressing the attack

private let sharp = AISkill(depth: 3, aggression: 1.5, awareness: 1)

private func distance(_ a: Square, _ b: Square) -> Int { max(abs(a.row - b.row), abs(a.col - b.col)) }

@Test func enemyClosesInWhenThereIsNothingToTake() throws {
    var state = board([
        Square(0, 1): Piece(side: .enemy, base: .knight),
        Square(0, 2): Piece(side: .enemy, base: .bishop),
        Square(7, 0): Piece(side: .player, base: .pawn)
    ], turn: .enemy)
    func gap() -> Int {
        state.squares(of: .enemy).filter { state.pieces[$0]?.base != .king }
            .map { distance($0, Square(7, 7)) }.reduce(0, +)
    }
    let start = gap()
    for _ in 0..<3 {
        let move = try #require(AI.bestMove(in: state))
        state = try Rules.apply(from: move.from, to: move.to, in: state).0
        if state.outcome != .ongoing { return }
        state.turn = .enemy
    }
    #expect(gap() < start)
}

@Test func enemyMovesAPieceOutOfDanger() throws {
    // The player's rook attacks an undefended enemy knight.
    let state = board([
        Square(3, 0): Piece(side: .enemy, base: .knight),
        Square(6, 0): Piece(side: .player, base: .rook),
        Square(7, 1): Piece(side: .player, base: .pawn)
    ], turn: .enemy)
    for skill in [AISkill.standard, sharp] {
        let move = try #require(AI.bestMove(in: state, skill: skill))
        let after = try Rules.apply(from: move.from, to: move.to, in: state).0
        let reply = Moves.allMoves(for: .player, in: after).contains { after.pieces[$0.to]?.base == .knight }
        #expect(!reply, "left the knight open after \(move)")
    }
}

@Test func leavingAPieceOpenScoresWorse() {
    let search = Search(side: .enemy, skill: .standard, positionsLeft: 1)
    let rook = Square(6, 0)
    // Same material, same distance to the King: only the rook's line differs.
    let open = board([Square(2, 0): Piece(side: .enemy, base: .knight), rook: Piece(side: .player, base: .rook)])
    let safe = board([Square(2, 1): Piece(side: .enemy, base: .knight), rook: Piece(side: .player, base: .rook)])
    #expect(search.evaluate(open) < search.evaluate(safe))
}

@Test func bossStaysHome() throws {
    var state = board([
        Square(1, 0): Piece(side: .enemy, base: .rook),
        Square(7, 0): Piece(side: .player, base: .pawn)
    ], turn: .enemy)
    for _ in 0..<4 {
        let move = try #require(AI.bestMove(in: state, skill: sharp))
        state = try Rules.apply(from: move.from, to: move.to, in: state).0
        if state.outcome != .ongoing { break }
        state.turn = .enemy
    }
    let king = state.pieces.first { $0.value.side == .enemy && $0.value.base == .king }
    #expect(king?.key.row == 0)
}

@Test func attackedSquaresIncludeEveryLegalCapture() {
    for seed: UInt64 in 0..<20 {
        let squad = RunState(seed: seed).squad
        var state = Generator.board(seed: seed, index: 7, squad: squad)
        for _ in 0..<12 where state.outcome == .ongoing {
            for side in [Side.player, .enemy] {
                for square in state.squares(of: side) {
                    guard let piece = state.pieces[square] else { continue }
                    let captures = Moves.legalTargets(from: square, in: state).filter { state.pieces[$0] != nil }
                    #expect(Set(captures).isSubset(of: Moves.attackedSquares(from: square, piece: piece, in: state)))
                }
                #expect(Moves.canMove(side, in: state) == !Moves.allMoves(for: side, in: state).isEmpty)
            }
            guard let move = AI.bestMove(in: state, skill: AISkill(depth: 1, aggression: 1, awareness: 1)),
                  let next = try? Rules.apply(from: move.from, to: move.to, in: state).0 else { break }
            state = next
        }
    }
}

// MARK: Skill and speed

@Test func skillRisesFromBoardToBoard() {
    let skills = Generator.difficulties.map(\.skill)
    for (easier, harder) in zip(skills, skills.dropFirst()) {
        #expect(harder.depth >= easier.depth)
        #expect(harder.aggression > easier.aggression)
        #expect(harder.awareness >= easier.awareness)
    }
}

@Test func searchStopsAtItsLimitAndStillMoves() throws {
    var state = Boards.crossfire()
    state.turn = .enemy
    let deep = AISkill(depth: 6, aggression: 1, awareness: 1)
    let shallow = AISkill(depth: 2, aggression: 1, awareness: 1)
    // Not enough for depth 3, so it falls back to what depth 2 found.
    let move = try #require(AI.bestMove(in: state, skill: deep, maxPositions: 500))
    #expect(move == AI.bestMove(in: state, skill: shallow))
    // Not enough for anything: still a legal move.
    let hurried = try #require(AI.bestMove(in: state, skill: deep, maxPositions: 1))
    #expect(Moves.legalTargets(from: hurried.from, in: state).contains(hurried.to))
}

@Test func sameBoardAlwaysGetsTheSameMove() {
    let pieces = Boards.crossfire().pieces.sorted { $0.key < $1.key }
    let moves = (0..<6).map { shift -> Move? in
        var state = Boards.crossfire()
        state.turn = .enemy
        state.pieces = [:]
        for i in pieces.indices {
            let (square, piece) = pieces[(i + shift * 2) % pieces.count]
            state.pieces[square] = piece
        }
        return AI.bestMove(in: state, skill: sharp)
    }
    #expect(moves.allSatisfy { $0 == moves[0] && $0 != nil })
}

// MARK: Danger squares

private let rookSquare = Square(0, 3), pawnSquare = Square(4, 3), behindSquare = Square(5, 3)

private func danger(rook: [BrickKind], pawn: [BrickKind] = [], turn: Side = .player) -> Set<Square> {
    AI.threatenedSquares(in: BoardState(pieces: [
        rookSquare: Piece(side: .enemy, base: .rook, stack: rook),
        pawnSquare: Piece(side: .player, base: .pawn, stack: pawn),
        behindSquare: Piece(side: .player, base: .king)
    ], turn: turn))
}

@Test func dangerSquaresAreTheSameBeforeAndAfterThePlayersMove() {
    #expect(danger(rook: [], turn: .player) == [pawnSquare])
    #expect(danger(rook: [], turn: .enemy) == [pawnSquare])
}

@Test func dangerSquaresIncludeAKingALaserCanReach() {
    #expect(danger(rook: [.laser]) == [pawnSquare, behindSquare])
}

@Test func dangerSquaresIncludeAPieceArmorWouldSave() {
    #expect(danger(rook: [], pawn: [.armor]) == [pawnSquare])
}

@Test func dangerSquaresLeaveOutAHarmlessPush() {
    func pushed(_ rook: [BrickKind]) -> Set<Square> {
        AI.threatenedSquares(in: BoardState(pieces: [
            rookSquare: Piece(side: .enemy, base: .rook, stack: rook),
            pawnSquare: Piece(side: .player, base: .pawn),
            Square(7, 7): Piece(side: .player, base: .king)
        ]))
    }
    #expect(pushed([.shield]).isEmpty)
    // With a Laser too, the pushed piece is hit. Mark the square it stands on now.
    #expect(pushed([.shield, .laser]) == [pawnSquare])
}
