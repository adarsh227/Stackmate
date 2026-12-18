import Foundation
import Observation
import GameCore

/// Owns the current game state and turns player input into state changes.
/// See docs/architecture.md, sections 1 and 4.
@MainActor
@Observable
final class GameSession {
    private(set) var board: BoardState
    /// The square the player tapped: one of their pieces (to move) or an enemy (to inspect).
    private(set) var selected: Square?
    private(set) var lastEvents: [Event] = []
    private(set) var aiThinking = false
    private(set) var threatened: Set<Square> = []
    private(set) var predicted: Move?
    /// Bumped on every move and capture, to trigger haptics.
    private(set) var moveCount = 0
    private(set) var captureCount = 0

    /// The board as it was before the player's move this turn, for Undo.
    private var undoState: BoardState?
    private let makeBoard: () -> BoardState

    init(makeBoard: @escaping () -> BoardState) {
        self.makeBoard = makeBoard
        self.board = makeBoard()
        refreshIntent()
    }

    static func demo() -> GameSession { GameSession(makeBoard: Boards.crossfire) }

    // MARK: What the screen shows

    var isPlayersTurn: Bool { board.turn == .player && board.outcome == .ongoing && !aiThinking }
    var canUndo: Bool { undoState != nil && !aiThinking }
    var canEndTurn: Bool { board.turn == .enemy && board.outcome == .ongoing && !aiThinking }

    var selectedPiece: Piece? { selected.flatMap { board.pieces[$0] } }

    var highlightedTargets: Set<Square> {
        guard isPlayersTurn, let selected, board.pieces[selected]?.side == .player else { return [] }
        return Set(Moves.legalTargets(from: selected, in: board))
    }

    var intentText: String {
        if aiThinking { return "Enemy is thinking…" }
        if board.turn == .enemy { return "Your move is done. Press End turn, or Undo to try something else." }
        guard let move = predicted, let attacker = board.pieces[move.from] else {
            return "The enemy has no moves right now."
        }
        if let target = board.pieces[move.to] {
            return "Enemy \(attacker.base.displayName) is eyeing your \(target.base.displayName) on \(move.to.name)."
        }
        return "Enemy \(attacker.base.displayName) plans to move to \(move.to.name)."
    }

    // MARK: Player input

    func tap(_ square: Square) {
        guard isPlayersTurn else {
            // Still allow inspecting pieces while waiting.
            selected = board.pieces[square] == nil ? nil : square
            return
        }
        if let from = selected, highlightedTargets.contains(square) {
            play(from: from, to: square)
        } else if board.pieces[square] != nil {
            selected = (selected == square) ? nil : square
        } else {
            selected = nil
        }
    }

    func undo() {
        guard let previous = undoState, !aiThinking else { return }
        board = previous
        undoState = nil
        selected = nil
        lastEvents = []
        refreshIntent()
    }

    func endTurn() {
        guard canEndTurn else { return }
        aiThinking = true
        selected = nil
        let snapshot = board
        Task {
            let move = await Task.detached(priority: .userInitiated) { AI.bestMove(in: snapshot) }.value
            // A short pause so the player can follow what happened.
            try? await Task.sleep(for: .milliseconds(250))
            if let move, let result = try? Rules.apply(from: move.from, to: move.to, in: self.board) {
                self.commit(result)
            }
            self.undoState = nil
            self.aiThinking = false
            self.refreshIntent()
        }
    }

    func restart() {
        board = makeBoard()
        undoState = nil
        selected = nil
        lastEvents = []
        aiThinking = false
        refreshIntent()
    }

    // MARK: Internals

    private func play(from: Square, to: Square) {
        guard let result = try? Rules.apply(from: from, to: to, in: board) else { return }
        undoState = board
        commit(result)
        selected = nil
        refreshIntent()
    }

    private func commit(_ result: (BoardState, [Event])) {
        board = result.0
        lastEvents = result.1
        moveCount += 1
        if result.1.contains(where: { if case .captured = $0 { return true } else { return false } }) {
            captureCount += 1
        }
    }

    private func refreshIntent() {
        guard board.outcome == .ongoing, board.turn == .player else {
            threatened = []
            predicted = nil
            return
        }
        threatened = AI.threatenedSquares(in: board)
        predicted = AI.predictedEnemyMove(in: board)
    }
}

extension BaseKind {
    var displayName: String { rawValue.capitalized }
}
