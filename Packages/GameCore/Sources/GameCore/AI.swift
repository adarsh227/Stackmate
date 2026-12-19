// On-device AI: a small alpha-beta search over the rules engine.
// See docs/functional-spec.md, section 6.

public struct Move: Equatable, Sendable {
    public var from: Square
    public var to: Square

    public init(from: Square, to: Square) {
        self.from = from
        self.to = to
    }
}

public enum AI {
    static let winScore = 10_000.0

    /// The best move for the side whose turn it is, or nil if it has none.
    /// Depth 2 means "my move, then the opponent's best reply".
    public static func bestMove(in state: BoardState, depth: Int = 2) -> Move? {
        guard state.outcome == .ongoing else { return nil }
        let side = state.turn
        var best: Move?
        var bestScore = -Double.infinity
        var alpha = -Double.infinity
        let beta = Double.infinity
        for move in orderedMoves(in: state) {
            guard let child = try? Rules.apply(from: move.from, to: move.to, in: state).0 else { continue }
            let score = scoreChild(child, for: side, depth: depth - 1, alpha: alpha, beta: beta)
            if score > bestScore {
                bestScore = score
                best = move
            }
            alpha = max(alpha, score)
        }
        return best
    }

    /// What the enemy would most likely do if it moved now. Used for the intent preview.
    public static func predictedEnemyMove(in state: BoardState) -> Move? {
        var copy = state
        copy.turn = .enemy
        return bestMove(in: copy, depth: 1)
    }

    /// Squares holding player pieces that any enemy piece could capture next turn.
    public static func threatenedSquares(in state: BoardState) -> Set<Square> {
        var copy = state
        copy.turn = .enemy
        var result = Set<Square>()
        for move in Moves.allMoves(for: .enemy, in: copy) where copy.pieces[move.to]?.side == .player {
            result.insert(move.to)
        }
        return result
    }

    /// Negamax with alpha-beta pruning. Returns the score from `side`'s point of view.
    static func scoreChild(_ state: BoardState, for side: Side, depth: Int, alpha: Double, beta: Double) -> Double {
        if state.outcome != .ongoing || depth <= 0 {
            return evaluate(state, for: side)
        }
        // The turn can come back to the same side if the opponent had to pass.
        if state.turn == side {
            return search(state, depth: depth, alpha: alpha, beta: beta)
        }
        return -search(state, depth: depth, alpha: -beta, beta: -alpha)
    }

    static func search(_ state: BoardState, depth: Int, alpha: Double, beta: Double) -> Double {
        let side = state.turn
        var alpha = alpha
        var best = -Double.infinity
        for move in orderedMoves(in: state) {
            guard let child = try? Rules.apply(from: move.from, to: move.to, in: state).0 else { continue }
            let score = scoreChild(child, for: side, depth: depth - 1, alpha: alpha, beta: beta)
            best = max(best, score)
            alpha = max(alpha, score)
            if alpha >= beta { break }
        }
        return best == -Double.infinity ? evaluate(state, for: side) : best
    }

    /// Captures first (biggest target first), so pruning cuts more of the tree.
    static func orderedMoves(in state: BoardState) -> [Move] {
        let moves = Moves.allMoves(for: state.turn, in: state).map { Move(from: $0.from, to: $0.to) }
        func gain(_ m: Move) -> Double { state.pieces[m.to].map(pieceValue) ?? 0 }
        return moves.enumerated()
            .sorted { a, b in
                let ga = gain(a.element), gb = gain(b.element)
                return ga != gb ? ga > gb : a.offset < b.offset
            }
            .map(\.element)
    }

    static func pieceValue(_ piece: Piece) -> Double {
        piece.base.value + piece.stack.reduce(0) { $0 + $1.value }
    }

    /// Material balance from `side`'s point of view, counting each brick on top of its base.
    public static func evaluate(_ state: BoardState, for side: Side) -> Double {
        switch state.outcome {
        case .playerWon: return side == .player ? winScore : -winScore
        case .enemyWon: return side == .enemy ? winScore : -winScore
        case .ongoing: break
        }
        // Add up whole tenths. `pieces` has no fixed order, and adding fractions in a different
        // order can round differently, which would let equal moves swap places between launches.
        var tenths = 0
        for piece in state.pieces.values {
            let value = Int((pieceValue(piece) * 10).rounded())
            tenths += piece.side == side ? value : -value
        }
        return Double(tenths) / 10
    }
}
