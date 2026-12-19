// Movement for each base, including the Jetpack brick.
// Row 0 is the enemy's back row; the player moves "up" (toward row 0).

public enum Moves {
    static let straight = [(1, 0), (-1, 0), (0, 1), (0, -1)]
    static let diagonal = [(1, 1), (1, -1), (-1, 1), (-1, -1)]
    static let knight = [(1, 2), (2, 1), (-1, 2), (-2, 1), (1, -2), (2, -1), (-1, -2), (-2, -1)]

    public static func legalTargets(from square: Square, in state: BoardState) -> [Square] {
        guard let piece = state.pieces[square] else { return [] }
        let jet = piece.has(.jetpack)
        switch piece.base {
        case .rook:
            return slide(from: square, piece: piece, in: state, directions: straight, jetpack: jet)
        case .bishop:
            return slide(from: square, piece: piece, in: state, directions: diagonal, jetpack: jet)
        case .queen:
            return slide(from: square, piece: piece, in: state, directions: straight + diagonal, jetpack: jet)
        case .king:
            return step(from: square, piece: piece, in: state, offsets: straight + diagonal)
        case .knight:
            return step(from: square, piece: piece, in: state, offsets: knight)
        case .pawn:
            return pawnTargets(from: square, piece: piece, in: state, jetpack: jet)
        }
    }

    /// Every legal move for one side, in a fixed order.
    public static func allMoves(for side: Side, in state: BoardState) -> [(from: Square, to: Square)] {
        var result: [(from: Square, to: Square)] = []
        for from in state.squares(of: side) {
            for to in legalTargets(from: from, in: state) {
                result.append((from, to))
            }
        }
        return result
    }

    /// Whether a side can move at all. Stops at the first move it finds.
    static func canMove(_ side: Side, in state: BoardState) -> Bool {
        state.pieces.contains { $0.value.side == side && !legalTargets(from: $0.key, in: state).isEmpty }
    }

    static func canEnter(_ target: Square, for piece: Piece, in state: BoardState) -> Bool {
        guard target.isOnBoard, state.terrain(at: target) == .floor else { return false }
        if let other = state.pieces[target] { return other.side != piece.side }
        return true
    }

    /// Slides in each direction until blocked. With a Jetpack, the piece may hop over
    /// one obstacle (a piece, wall or gap) per move and keep sliding.
    static func slide(from start: Square, piece: Piece, in state: BoardState,
                      directions: [(Int, Int)], jetpack: Bool) -> [Square] {
        var result: [Square] = []
        for (dr, dc) in directions {
            var hopsLeft = jetpack ? 1 : 0
            var current = start.offset(dr, dc)
            while current.isOnBoard {
                let terrain = state.terrain(at: current)
                if terrain != .floor {
                    if hopsLeft > 0 { hopsLeft -= 1; current = current.offset(dr, dc); continue }
                    break
                }
                if let other = state.pieces[current] {
                    if other.side != piece.side { result.append(current) }
                    if hopsLeft > 0 { hopsLeft -= 1; current = current.offset(dr, dc); continue }
                    break
                }
                result.append(current)
                current = current.offset(dr, dc)
            }
        }
        return result
    }

    /// Squares a piece could capture on, whoever stands there now. Unlike `legalTargets`, this
    /// includes squares held by its own side, which are the ones it defends.
    static func attackedSquares(from start: Square, piece: Piece, in state: BoardState) -> [Square] {
        switch piece.base {
        case .king: return (straight + diagonal).map { start.offset($0.0, $0.1) }.filter(\.isOnBoard)
        case .knight: return knight.map { start.offset($0.0, $0.1) }.filter(\.isOnBoard)
        case .pawn:
            let forward = piece.side == .player ? -1 : 1
            return [start.offset(forward, -1), start.offset(forward, 1)].filter(\.isOnBoard)
        case .rook, .bishop, .queen:
            let directions = piece.base == .rook ? straight : piece.base == .bishop ? diagonal : straight + diagonal
            var result: [Square] = []
            for (dr, dc) in directions {
                var hopsLeft = piece.has(.jetpack) ? 1 : 0
                var current = start.offset(dr, dc)
                while current.isOnBoard {
                    let isFloor = state.terrain(at: current) == .floor
                    if isFloor { result.append(current) }
                    if !isFloor || state.pieces[current] != nil {
                        guard hopsLeft > 0 else { break }
                        hopsLeft -= 1
                    }
                    current = current.offset(dr, dc)
                }
            }
            return result
        }
    }

    static func step(from start: Square, piece: Piece, in state: BoardState, offsets: [(Int, Int)]) -> [Square] {
        offsets
            .map { start.offset($0.0, $0.1) }
            .filter { canEnter($0, for: piece, in: state) }
    }

    static func pawnTargets(from start: Square, piece: Piece, in state: BoardState, jetpack: Bool) -> [Square] {
        let forward = piece.side == .player ? -1 : 1
        var result: [Square] = []
        let ahead = start.offset(forward, 0)
        if ahead.isOnBoard {
            if state.terrain(at: ahead) == .floor, state.pieces[ahead] == nil {
                result.append(ahead)
            } else if jetpack {
                let hop = start.offset(2 * forward, 0)
                if hop.isOnBoard, state.terrain(at: hop) == .floor, state.pieces[hop] == nil {
                    result.append(hop)
                }
            }
        }
        for dc in [-1, 1] {
            let diagonal = start.offset(forward, dc)
            if diagonal.isOnBoard, let other = state.pieces[diagonal], other.side != piece.side {
                result.append(diagonal)
            }
        }
        return result
    }
}
