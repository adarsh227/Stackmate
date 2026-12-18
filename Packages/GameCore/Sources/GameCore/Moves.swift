// Basic chess movement for each base. Brick effects (Jetpack, Shield and so on) come next.
// Row 0 is the enemy's back row; the player moves "up" (toward row 0).

public enum Moves {
    public static func legalTargets(from square: Square, in state: BoardState) -> [Square] {
        guard let piece = state.pieces[square] else { return [] }
        switch piece.base {
        case .rook:
            return slide(from: square, piece: piece, in: state, directions: [(1, 0), (-1, 0), (0, 1), (0, -1)])
        case .bishop:
            return slide(from: square, piece: piece, in: state, directions: [(1, 1), (1, -1), (-1, 1), (-1, -1)])
        case .queen:
            return slide(from: square, piece: piece, in: state,
                         directions: [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)])
        case .king:
            return step(from: square, piece: piece, in: state,
                        offsets: [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)])
        case .knight:
            return step(from: square, piece: piece, in: state,
                        offsets: [(1, 2), (2, 1), (-1, 2), (-2, 1), (1, -2), (2, -1), (-1, -2), (-2, -1)])
        case .pawn:
            return pawnTargets(from: square, piece: piece, in: state)
        }
    }

    static func canEnter(_ target: Square, for piece: Piece, in state: BoardState) -> Bool {
        guard target.isOnBoard, state.terrain(at: target) == .floor else { return false }
        if let other = state.pieces[target] { return other.side != piece.side }
        return true
    }

    static func slide(from start: Square, piece: Piece, in state: BoardState, directions: [(Int, Int)]) -> [Square] {
        var result: [Square] = []
        for (dr, dc) in directions {
            var current = Square(start.row + dr, start.col + dc)
            while current.isOnBoard {
                let terrain = state.terrain(at: current)
                if terrain == .wall { break }
                if terrain == .gap { break }
                if let other = state.pieces[current] {
                    if other.side != piece.side { result.append(current) }
                    break
                }
                result.append(current)
                current = Square(current.row + dr, current.col + dc)
            }
        }
        return result
    }

    static func step(from start: Square, piece: Piece, in state: BoardState, offsets: [(Int, Int)]) -> [Square] {
        offsets
            .map { Square(start.row + $0.0, start.col + $0.1) }
            .filter { canEnter($0, for: piece, in: state) }
    }

    static func pawnTargets(from start: Square, piece: Piece, in state: BoardState) -> [Square] {
        let forward = piece.side == .player ? -1 : 1
        var result: [Square] = []
        let ahead = Square(start.row + forward, start.col)
        if ahead.isOnBoard, state.terrain(at: ahead) == .floor, state.pieces[ahead] == nil {
            result.append(ahead)
        }
        for dc in [-1, 1] {
            let diagonal = Square(start.row + forward, start.col + dc)
            if diagonal.isOnBoard, let other = state.pieces[diagonal], other.side != piece.side {
                result.append(diagonal)
            }
        }
        return result
    }
}
