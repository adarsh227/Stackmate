// Plays bots against the enemy AI on generated boards and prints how each board went.
// Run it after changing the AI or the difficulty table:  swift run -c release balance [seeds]
import Foundation
import GameCore

/// A stand-in for a person. Both bots walk toward the enemy King when nothing better is on offer.
enum Bot: String, CaseIterable, Sendable {
    /// Takes the most valuable thing it can and never checks what the enemy does next.
    case greedy
    /// Also looks at the enemy's best reply.
    case careful

    func move(in state: BoardState) -> Move? {
        guard let king = state.pieces.first(where: { $0.value.side == .enemy && $0.value.base == .king })?.key
        else { return nil }
        func distance(_ s: Square) -> Int { max(abs(s.row - king.row), abs(s.col - king.col)) }
        var best: Move?
        var top = -Double.infinity
        for (from, to) in Moves.allMoves(for: .player, in: state) {
            guard let next = try? Rules.apply(from: from, to: to, in: state).0 else { continue }
            var score = AI.evaluate(next, for: .player)
            if self == .careful, next.outcome == .ongoing, next.turn == .enemy {
                for reply in Moves.allMoves(for: .enemy, in: next) where next.pieces[reply.to] != nil {
                    guard let after = try? Rules.apply(from: reply.from, to: reply.to, in: next).0 else { continue }
                    score = min(score, AI.evaluate(after, for: .player))
                }
            }
            if state.pieces[from]?.base != .king { score += 0.05 * Double(distance(from) - distance(to)) }
            // A fixed wobble, so the bot doesn't step back and forth between equal moves.
            score += Double((to.row * 31 + to.col * 17 + state.pieces.count * 7 + from.col * 5) % 10) * 0.004
            if score > top { top = score; best = Move(from: from, to: to) }
        }
        return best
    }
}

struct Tally: Sendable {
    var won = 0, lost = 0, stalled = 0
    var enemyMoves = 0, pressing = 0
    var times: [Double] = []
}

/// True if the move takes something, or ends nearer the player's King, or attacks a player piece.
func isPressing(_ move: Move, before: BoardState, after: BoardState) -> Bool {
    if before.pieces[move.to] != nil { return true }
    if let king = before.pieces.first(where: { $0.value.side == .player && $0.value.base == .king })?.key {
        func distance(_ s: Square) -> Int { max(abs(s.row - king.row), abs(s.col - king.col)) }
        if distance(move.to) < distance(move.from) { return true }
    }
    return Moves.legalTargets(from: move.to, in: after).contains { after.pieces[$0]?.side == .player }
}

func play(_ bot: Bot, board index: Int, seeds: Range<UInt64>) throws -> Tally {
    var tally = Tally()
    for seed in seeds {
        // Roughly what a player has by then: the starting squad plus a brick per piece every two boards.
        let squad = RunState(seed: seed).squad.map { piece in
            Piece(side: .player, base: piece.base, stack: piece.stack + Array(repeating: .armor, count: index / 2))
        }
        var state = Generator.board(seed: seed, index: index, squad: squad)
        for _ in 0..<120 where state.outcome == .ongoing {
            if state.turn == .player {
                guard let move = bot.move(in: state) else { break }
                state = try Rules.apply(from: move.from, to: move.to, in: state).0
            } else {
                let start = ContinuousClock.now
                guard let move = enemyMove(in: state, board: index) else { break }
                let elapsed = (ContinuousClock.now - start) / .milliseconds(1)
                let next = try Rules.apply(from: move.from, to: move.to, in: state).0
                tally.times.append(elapsed)
                tally.enemyMoves += 1
                if isPressing(move, before: state, after: next) { tally.pressing += 1 }
                state = next
            }
        }
        switch state.outcome {
        case .playerWon: tally.won += 1
        case .enemyWon: tally.lost += 1
        case .ongoing: tally.stalled += 1
        }
    }
    return tally
}

func enemyMove(in state: BoardState, board index: Int) -> Move? {
    AI.bestMove(in: state, skill: Generator.difficulties[index].skill)
}

let seeds = UInt64(CommandLine.arguments.dropFirst().first ?? "16") ?? 16
for bot in Bot.allCases {
    print("\(bot.rawValue) bot, \(seeds) games per board")
    print("board   won  lost  stalled   lost%  pressing%   ms typical   ms 95%   ms worst")
    // Half the cores, so the timings aren't inflated by the games competing for them.
    let results = await withTaskGroup(of: (Int, Tally?).self) { group in
        var all: [Int: Tally] = [:]
        var next = 0
        func add() { let i = next; next += 1; group.addTask { (i, try? play(bot, board: i, seeds: 0..<seeds)) } }
        while next < min(4, Generator.boardCount) { add() }
        for await (i, tally) in group {
            all[i] = tally
            if next < Generator.boardCount { add() }
        }
        return all
    }
    var lost = 0, games = 0
    for index in 0..<Generator.boardCount {
        guard let t = results[index] else { print("board \(index + 1) failed"); continue }
        let times = t.times.sorted(), n = t.won + t.lost + t.stalled
        func at(_ q: Double) -> Double { times.isEmpty ? 0 : times[Int(Double(times.count - 1) * q)] }
        print(String(format: "%5d %5d %5d %8d %6.0f%% %9.0f%% %12.1f %8.1f %10.1f", index + 1, t.won, t.lost, t.stalled,
                     100 * Double(t.lost) / Double(n), 100 * Double(t.pressing) / Double(max(t.enemyMoves, 1)),
                     at(0.5), at(0.95), at(1)))
        lost += t.lost; games += n
    }
    print("lost \(lost) of \(games)\n")
}
