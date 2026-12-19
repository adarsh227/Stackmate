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

/// How hard the enemy plays. Each board has its own, from gentle to sharp: see `Generator.difficulties`.
public struct AISkill: Sendable, Equatable {
    /// How many moves ahead it looks, counting both sides.
    public let depth: Int
    /// How much it wants to close in on the player's King. 0 waits, 1 is normal.
    public let aggression: Double
    /// How much it notices pieces left open to capture, on both sides. 0 is blind to them.
    public let awareness: Double

    public init(depth: Int, aggression: Double, awareness: Double) {
        self.depth = depth
        self.aggression = aggression
        self.awareness = awareness
    }

    public static let standard = AISkill(depth: 2, aggression: 1, awareness: 1)
}

public enum AI {
    static let winScore = 10_000.0

    /// The best move for the side whose turn it is, or nil if it has none.
    ///
    /// Searches one level deeper at a time. If a level would take more than `maxPositions`, it keeps
    /// the answer from the level before. That caps the thinking time, and because it counts
    /// positions rather than seconds, the same board still always gets the same move.
    public static func bestMove(in state: BoardState, skill: AISkill = .standard,
                                maxPositions: Int = 12_000) -> Move? {
        guard state.outcome == .ongoing else { return nil }
        var search = Search(side: state.turn, skill: skill, positionsLeft: maxPositions)
        var ranked = orderedMoves(in: state)
        for depth in min(2, skill.depth)...max(2, skill.depth) where depth <= skill.depth {
            var scored: [(move: Move, score: Double)] = []
            var best = -Double.infinity
            for move in ranked {
                let score = search.score(after(move, in: state), depth: depth - 1, alpha: best, beta: .infinity)
                if search.positionsLeft <= 0 { return ranked.first }
                scored.append((move, score))
                best = max(best, score)
            }
            // Trying the best moves first lets the next level skip more. A move that only tied is
            // really "no better than", so the first one found stays ahead.
            ranked = scored.enumerated()
                .sorted { $0.element.score != $1.element.score ? $0.element.score > $1.element.score : $0.offset < $1.offset }
                .map(\.element.move)
        }
        return ranked.first
    }

    static func after(_ move: Move, in state: BoardState) -> BoardState {
        guard let mover = state.pieces[move.from] else { return state }
        return Rules.applyLegal(mover, from: move.from, to: move.to, in: state).0
    }

    /// What the enemy would most likely do if it moved now. Used for the intent preview.
    public static func predictedEnemyMove(in state: BoardState, skill: AISkill = .standard) -> Move? {
        var copy = state
        copy.turn = .enemy
        return bestMove(in: copy, skill: skill)
    }

    /// Squares holding player pieces the enemy could hit next turn: captured, or saved only by Armor.
    /// Plays out each move, so it covers Lasers reaching past the target, and leaves out a Shield's harmless push.
    public static func threatenedSquares(in state: BoardState) -> Set<Square> {
        var copy = state
        copy.turn = .enemy
        var result = Set<Square>()
        for move in Moves.allMoves(for: .enemy, in: copy) where copy.pieces[move.to] != nil {
            guard let mover = copy.pieces[move.from] else { continue }
            let events = Rules.applyLegal(mover, from: move.from, to: move.to, in: copy).1
            var pushedFrom: [Square: Square] = [:]
            for event in events {
                switch event {
                case .pushed(let from, let to): pushedFrom[to] = from
                case .captured(_, let square), .armorAbsorbed(let square): result.insert(pushedFrom[square] ?? square)
                default: break
                }
            }
        }
        return result
    }

    /// Captures first (biggest target first), so pruning cuts more of the tree.
    static func orderedMoves(in state: BoardState) -> [Move] {
        let moves = Moves.allMoves(for: state.turn, in: state).map { Move(from: $0.from, to: $0.to) }
        func gain(_ m: Move) -> Double { state.pieces[m.to].map(pieceValue) ?? 0 }
        return moves.map { (move: $0, gain: gain($0)) }.enumerated()
            .sorted { a, b in
                a.element.gain != b.element.gain ? a.element.gain > b.element.gain : a.offset < b.offset
            }
            .map(\.element.move)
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

/// Alpha-beta search. Every score is from the point of view of `side`, the one choosing a move.
struct Search {
    let side: Side
    let skill: AISkill
    /// Counts down as positions are scored. At 0 the search gives up and its scores mean nothing.
    var positionsLeft: Int

    mutating func score(_ state: BoardState, depth: Int, alpha: Double, beta: Double) -> Double {
        // Win sooner and lose later: an unused level of depth is worth a point.
        switch state.outcome {
        case .ongoing: break
        case .playerWon: return side == .player ? AI.winScore + Double(depth) : -AI.winScore - Double(depth)
        case .enemyWon: return side == .enemy ? AI.winScore + Double(depth) : -AI.winScore - Double(depth)
        }
        guard positionsLeft > 0 else { return 0 }
        guard depth > 0 else {
            positionsLeft -= 1
            return evaluate(state)
        }

        // Whose turn it is comes from the board, because a side with no moves passes.
        let maximizing = state.turn == side
        var alpha = alpha, beta = beta
        var best = maximizing ? -Double.infinity : Double.infinity
        for move in AI.orderedMoves(in: state) {
            let value = score(AI.after(move, in: state), depth: depth - 1, alpha: alpha, beta: beta)
            if maximizing {
                best = max(best, value)
                alpha = max(alpha, value)
            } else {
                best = min(best, value)
                beta = min(beta, value)
            }
            if alpha >= beta { break }
        }
        return best.isInfinite ? evaluate(state) : best
    }

    /// Material, plus what a person would notice: who is attacked and undefended, how close the
    /// attack is to the other King, and how safe its own King is.
    ///
    /// Adds whole thousandths, so the order `pieces` comes in can't change the result.
    func evaluate(_ state: BoardState) -> Double {
        var mine = Attacks(), theirs = Attacks()
        var myKing: Square?, theirKing: Square?
        for (square, piece) in state.pieces {
            let isMine = piece.side == side
            if piece.base == .king { if isMine { myKing = square } else { theirKing = square } }
            let cost = Self.thousandths(AI.pieceValue(piece))
            for target in Moves.attackedSquares(from: square, piece: piece, in: state) {
                if isMine { mine.add(target, cost: cost) } else { theirs.add(target, cost: cost) }
            }
        }

        var total = 0
        for (square, piece) in state.pieces {
            let isMine = piece.side == side
            let sign = isMine ? 1 : -1
            let value = Self.thousandths(AI.pieceValue(piece))
            total += sign * value

            // A piece that can be taken for less than it costs the taker is as good as half lost,
            // or a little lost if its owner moves next and can still save it.
            if piece.base != .king, let cheapest = (isMine ? theirs : mine).cheapest(on: square) {
                let isDefended = (isMine ? mine : theirs).cheapest(on: square) != nil
                // Armor means a hit only costs that brick.
                let exposed = piece.has(.armor) ? Self.thousandths(BrickKind.armor.value) : value
                let loss = isDefended ? max(0, exposed - cheapest) : exposed
                let share = state.turn == piece.side ? 0.15 : 0.55
                total -= sign * Int(Double(loss) * share * skill.awareness)
            }

            guard isMine, piece.base != .king else { continue }
            if let king = theirKing {
                // Close in, but don't let a lone piece's march outweigh a pawn.
                total += Int(Double(45 * (7 - Self.distance(square, king))) * skill.aggression)
            }
            if piece.roomLeft > 0, !state.looseBricks.isEmpty {
                let nearest = state.looseBricks.keys.map { Self.distance(square, $0) }.min() ?? 7
                total += max(0, 3 - nearest) * 15
            }
        }

        if let king = theirKing {
            total += Int(Double(mine.pressure(on: king)) * skill.aggression)
        }
        if let king = myKing {
            // Keep the boss home and its surroundings covered.
            total -= Int(Double(theirs.pressure(on: king)) * skill.awareness)
            let home = side == .enemy ? 0 : 7
            total -= 120 * abs(king.row - home)
        }
        return Double(total) / 1_000
    }

    private static func thousandths(_ value: Double) -> Int { Int((value * 1_000).rounded()) }

    private static func distance(_ a: Square, _ b: Square) -> Int { max(abs(a.row - b.row), abs(a.col - b.col)) }
}

/// Which squares one side attacks, and the value of the cheapest piece attacking each.
private struct Attacks {
    private var cheapest = [Int](repeating: .max, count: 64)

    mutating func add(_ square: Square, cost: Int) {
        cheapest[square.index] = min(cheapest[square.index], cost)
    }

    func cheapest(on square: Square) -> Int? {
        let cost = cheapest[square.index]
        return cost == .max ? nil : cost
    }

    /// How hemmed in a King is: squares around it that are attacked, and above all its own.
    func pressure(on king: Square) -> Int {
        70 * king.neighbors.filter { cheapest(on: $0) != nil }.count + (cheapest(on: king) == nil ? 0 : 500)
    }
}
