// The rules engine: turns (state, move) into a new state plus events for the UI to animate.
// Brick effects are described in docs/functional-spec.md, section 4.3.

public enum Event: Equatable, Sendable {
    case moved(from: Square, to: Square)
    case captured(Piece, at: Square)
    case shattered([BrickKind], from: Square, to: [Square])
    case pickedUp([BrickKind], at: Square)
    case pushed(from: Square, to: Square)
    case armorAbsorbed(at: Square)
    case laserHit(at: Square)
    case bombExploded(at: Square, damaged: [Square])
    case magnetPulled(BrickKind, from: Square, to: Square)
    case turnPassed(Side)
    case gameOver(Outcome)
}

public enum RulesError: Error, Equatable {
    case gameIsOver
    case notYourPiece
    case illegalMove
}

public enum Rules {
    /// Applies one move for the side whose turn it is, then hands the turn over.
    public static func apply(from: Square, to: Square, in input: BoardState) throws -> (BoardState, [Event]) {
        guard input.outcome == .ongoing else { throw RulesError.gameIsOver }
        guard let mover = input.pieces[from], mover.side == input.turn else { throw RulesError.notYourPiece }
        guard Moves.legalTargets(from: from, in: input).contains(to) else { throw RulesError.illegalMove }
        return applyLegal(mover, from: from, to: to, in: input)
    }

    /// Applies a move already known to be legal. The AI calls this directly with moves it generated.
    static func applyLegal(_ mover: Piece, from: Square, to: Square, in input: BoardState) -> (BoardState, [Event]) {
        var state = input
        var events: [Event] = []
        var attacker = mover

        // Magnet: before moving, pull the top brick off the tallest adjacent enemy.
        if attacker.has(.magnet), attacker.roomLeft > 0 {
            let victims = from.neighbors
                .filter { state.pieces[$0]?.side == attacker.side.opponent && !(state.pieces[$0]?.stack.isEmpty ?? true) }
                .filter { !(state.pieces[$0]?.has(.anchor) ?? false) }
                .sorted { (state.pieces[$0]?.stack.count ?? 0, $1) > (state.pieces[$1]?.stack.count ?? 0, $0) }
            if let victimSquare = victims.first, var victim = state.pieces[victimSquare] {
                let brick = victim.stack.removeFirst()
                state.pieces[victimSquare] = victim
                attacker.stack.insert(brick, at: 0)
                events.append(.magnetPulled(brick, from: victimSquare, to: from))
            }
        }
        state.pieces[from] = attacker

        var landing = to
        if let target = state.pieces[to] {
            let direction = unitDirection(from: from, to: to)
            var pushSquare: Square?
            if attacker.has(.shield), !target.has(.anchor), let direction {
                let candidate = to.offset(direction.0, direction.1)
                if candidate.isOnBoard, state.terrain(at: candidate) == .floor, state.pieces[candidate] == nil {
                    pushSquare = candidate
                }
            }
            if let pushSquare {
                // Shield: push the target back instead of capturing it. The attacker stays put.
                state.pieces[to] = nil
                state.pieces[pushSquare] = target
                events.append(.pushed(from: to, to: pushSquare))
                landing = from
            } else if hit(to, in: &state, events: &events) == .absorbed {
                // Armor soaked up the hit. The attacker stays put.
                landing = from
            }
            // Laser: also hits the next square in the same line.
            if attacker.has(.laser), let direction {
                let beyond = to.offset(direction.0, direction.1)
                if beyond.isOnBoard, let other = state.pieces[beyond], other.side == attacker.side.opponent {
                    events.append(.laserHit(at: beyond))
                    _ = hit(beyond, in: &state, events: &events)
                }
            }
        }

        if landing != from, let moved = state.pieces[from] {
            // Read the attacker back from the board: a Bomb may have knocked a brick off it.
            state.pieces[from] = nil
            state.pieces[landing] = moved
            events.append(.moved(from: from, to: landing))
            pickUp(at: landing, in: &state, events: &events)
        }

        // Win or loss.
        let outcome = checkOutcome(state)
        state.outcome = outcome
        if outcome != .ongoing {
            events.append(.gameOver(outcome))
            return (state, events)
        }

        // Hand over the turn. If the next side has no legal moves, it passes.
        state.turn = state.turn.opponent
        if !Moves.canMove(state.turn, in: state) {
            events.append(.turnPassed(state.turn))
            state.turn = state.turn.opponent
        }
        return (state, events)
    }

    enum HitResult { case absorbed, captured }

    /// Hits the piece on a square: Armor absorbs it, otherwise the piece is captured,
    /// its bricks shatter onto nearby squares, and a Bomb damages its neighbours.
    @discardableResult
    static func hit(_ square: Square, in state: inout BoardState, events: inout [Event]) -> HitResult {
        guard var target = state.pieces[square] else { return .captured }
        if target.remove(.armor) {
            state.pieces[square] = target
            events.append(.armorAbsorbed(at: square))
            return .absorbed
        }
        state.pieces[square] = nil
        events.append(.captured(target, at: square))

        if target.has(.bomb) {
            var damaged: [Square] = []
            for n in square.neighbors {
                if var neighbour = state.pieces[n], neighbour.side != target.side, !neighbour.stack.isEmpty {
                    neighbour.stack.removeFirst()
                    state.pieces[n] = neighbour
                    damaged.append(n)
                }
            }
            events.append(.bombExploded(at: square, damaged: damaged))
        }

        let bricks = target.stack.filter { $0 != .bomb }
        if !bricks.isEmpty {
            let spots = scatterSquares(around: square, in: state)
            var placed: [Square] = []
            for (i, brick) in bricks.enumerated() {
                let spot = spots.isEmpty ? square : spots[i % spots.count]
                state.looseBricks[spot, default: []].append(brick)
                placed.append(spot)
            }
            events.append(.shattered(bricks, from: square, to: placed))
        }
        return .captured
    }

    /// Empty floor squares next to a capture, where shattered bricks land.
    static func scatterSquares(around square: Square, in state: BoardState) -> [Square] {
        square.neighbors.filter { state.terrain(at: $0) == .floor && state.pieces[$0] == nil }.sorted()
    }

    static func pickUp(at square: Square, in state: inout BoardState, events: inout [Event]) {
        guard var piece = state.pieces[square], let loose = state.looseBricks[square], !loose.isEmpty else { return }
        let taken = Array(loose.prefix(piece.roomLeft))
        guard !taken.isEmpty else { return }
        piece.stack.insert(contentsOf: taken, at: 0)
        state.pieces[square] = piece
        let left = Array(loose.dropFirst(taken.count))
        state.looseBricks[square] = left.isEmpty ? nil : left
        events.append(.pickedUp(taken, at: square))
    }

    /// Direction of a straight or diagonal move, or nil for knight jumps.
    static func unitDirection(from: Square, to: Square) -> (Int, Int)? {
        let dr = to.row - from.row, dc = to.col - from.col
        guard dr == 0 || dc == 0 || abs(dr) == abs(dc) else { return nil }
        return (dr.signum(), dc.signum())
    }

    public static func checkOutcome(_ state: BoardState) -> Outcome {
        let playerKing = state.pieces.values.contains { $0.side == .player && $0.base == .king }
        if !playerKing { return .enemyWon }
        let enemies = state.pieces.values.filter { $0.side == .enemy }
        let enemyKing = enemies.contains { $0.base == .king }
        if !enemyKing || enemies.isEmpty { return .playerWon }
        if enemies.allSatisfy({ $0.base == .king }) { return .playerWon }
        return .ongoing
    }
}
