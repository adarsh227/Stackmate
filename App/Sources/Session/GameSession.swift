import Foundation
import Observation
import GameCore

/// Owns the current game state and turns player input into state changes.
/// See docs/architecture.md, sections 1 and 4.
@MainActor
@Observable
final class GameSession {
    var board: BoardState
    var selected: Square?

    init(board: BoardState) {
        self.board = board
    }

    var highlightedTargets: [Square] {
        guard let selected else { return [] }
        return Moves.legalTargets(from: selected, in: board)
    }

    func tap(_ square: Square) {
        if let selected, highlightedTargets.contains(square), let piece = board.pieces[selected] {
            board.pieces[selected] = nil
            board.pieces[square] = piece
            self.selected = nil
        } else if board.pieces[square]?.side == .player {
            selected = square
        } else {
            selected = nil
        }
    }

    static func demo() -> GameSession {
        var state = BoardState(pieces: [
            Square(0, 4): Piece(side: .enemy, base: .king, stack: [.armor, .shield]),
            Square(1, 1): Piece(side: .enemy, base: .rook, stack: [.laser]),
            Square(2, 3): Piece(side: .enemy, base: .pawn),
            Square(6, 3): Piece(side: .player, base: .rook, stack: [.armor, .laser, .shield]),
            Square(6, 6): Piece(side: .player, base: .knight, stack: [.jetpack]),
            Square(7, 4): Piece(side: .player, base: .queen, stack: [.magnet]),
            Square(7, 2): Piece(side: .player, base: .king)
        ])
        state.terrain[4][0] = .wall
        state.terrain[4][1] = .wall
        state.terrain[3][6] = .gap
        state.terrain[3][7] = .gap
        return GameSession(board: state)
    }
}
