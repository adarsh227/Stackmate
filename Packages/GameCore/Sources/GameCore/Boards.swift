// Hand-made boards. The procedural generator (plan step 3) will replace these.

public enum Boards {
    /// "Crossfire": the board from the mockup.
    public static func crossfire() -> BoardState {
        var state = BoardState(pieces: [
            Square(0, 4): Piece(side: .enemy, base: .king, stack: [.armor, .shield]),
            Square(1, 1): Piece(side: .enemy, base: .rook, stack: [.laser]),
            Square(2, 6): Piece(side: .enemy, base: .knight, stack: [.bomb]),
            Square(2, 3): Piece(side: .enemy, base: .pawn),
            Square(2, 4): Piece(side: .enemy, base: .pawn, stack: [.shield]),
            Square(1, 5): Piece(side: .enemy, base: .bishop),

            Square(7, 2): Piece(side: .player, base: .king),
            Square(7, 4): Piece(side: .player, base: .queen, stack: [.magnet]),
            Square(6, 3): Piece(side: .player, base: .rook, stack: [.armor, .laser, .shield]),
            Square(6, 6): Piece(side: .player, base: .knight, stack: [.jetpack]),
            Square(5, 1): Piece(side: .player, base: .pawn)
        ])
        state.terrain[4][0] = .wall
        state.terrain[4][1] = .wall
        state.terrain[3][6] = .gap
        state.terrain[3][7] = .gap
        state.looseBricks[Square(4, 5)] = [.armor]
        return state
    }
}
