import Foundation
import Observation
import OSLog
import GameCore
import GameSave

/// Owns the current run, turns player input into state changes, and saves after each one.
/// See docs/architecture.md, sections 1 and 4.
@MainActor
@Observable
final class GameSession {
    private(set) var run: RunState
    private(set) var profile: Profile
    /// False while the home screen is showing.
    private(set) var isPlaying = false
    /// True when `run` is a run in progress that can be continued.
    private(set) var hasRunInProgress: Bool
    /// True if the run that just ended beat the old best score.
    private(set) var isNewBest = false
    let entitlements = Entitlements()

    /// The square the player tapped: one of their pieces (to move) or an enemy (to inspect).
    private(set) var selected: Square?
    private(set) var aiThinking = false
    private(set) var threatened: Set<Square> = []
    private(set) var predicted: Move?
    /// True while the enemy's next move is being worked out for the preview.
    private var isPredicting = false
    /// Bumped on every move, capture and attached brick, to trigger haptics.
    private(set) var moveCount = 0
    private(set) var captureCount = 0
    private(set) var snapCount = 0

    /// The run as it was before the player's move this turn, for Undo.
    private var undoState: RunState?
    private var enemyTurn: Task<Void, Never>?
    private var prediction: Task<Void, Never>?
    private let store: SaveStore
    private let log = Logger(subsystem: "Stackmate", category: "save")

    init(store: SaveStore = .standard()) {
        self.store = store
        profile = store.loadProfile()
        let saved = store.loadRun()
        // A finished run has nothing to continue.
        hasRunInProgress = saved.map { $0.phase != .summary } ?? false
        run = saved ?? RunState(seed: .random(in: .min ... .max))
        refreshIntent()
    }

    // MARK: Runs

    func newRun() {
        resetTurn()
        run = RunState(seed: .random(in: .min ... .max))
        hasRunInProgress = true
        isNewBest = false
        isPlaying = true
        refreshIntent()
        save()
    }

    func continueRun() { isPlaying = true }

    func goHome() {
        // An enemy turn cut short is simply played again when the run continues.
        resetTurn()
        refreshIntent()
        isPlaying = false
    }

    /// Moves on from a won or lost board.
    func finishBoard() {
        change {
            try $0.finishBoard(isFullGameUnlocked: entitlements.isFullGameUnlocked, pool: profile.unlockedBricks)
        }
    }

    // MARK: What the battle screen shows

    var board: BoardState { run.board }
    var isPlayersTurn: Bool { board.turn == .player && board.outcome == .ongoing && !aiThinking }
    var canUndo: Bool { undoState != nil && board.outcome == .ongoing && !aiThinking }
    var canEndTurn: Bool { board.turn == .enemy && board.outcome == .ongoing && !aiThinking }
    var canRestart: Bool { board.outcome == .ongoing && !aiThinking }

    var boardCaption: String {
        let salvage = "\(run.salvage) SALVAGE"
        return Generator.isBossBoard(run.boardIndex) ? "BOSS BOARD · \(salvage)" : salvage
    }

    var selectedPiece: Piece? { selected.flatMap { board.pieces[$0] } }

    var highlightedTargets: Set<Square> {
        guard isPlayersTurn, let selected, board.pieces[selected]?.side == .player else { return [] }
        return Set(Moves.legalTargets(from: selected, in: board))
    }

    /// The line above the board. Names the enemy's likely move only if asked to.
    func bannerText(naming namesMove: Bool) -> String {
        if aiThinking { return "Enemy is thinking…" }
        if canEndTurn {
            guard threatened.isEmpty else { return dangerText }
            return canUndo ? "Nothing is in danger. End turn, or Undo." : "Nothing is in danger. Press End turn."
        }
        guard namesMove else { return dangerText }
        if isPredicting { return "Enemy is thinking…" }
        guard let move = predicted, let attacker = board.pieces[move.from] else {
            return "The enemy has no moves right now."
        }
        if let target = board.pieces[move.to] {
            return "Enemy \(attacker.base.displayName) is eyeing your \(target.base.displayName) on \(move.to.name)."
        }
        return "Enemy \(attacker.base.displayName) plans to move to \(move.to.name)."
    }

    private var dangerText: String {
        let others = threatened.filter { board.pieces[$0]?.base != .king }.count
        let pieces = others == 1 ? "1 other piece" : "\(others) other pieces"
        if others < threatened.count {
            return others == 0 ? "Your King is in danger!" : "Your King and \(pieces) are in danger!"
        }
        switch others {
        case 0: return "None of your pieces are in danger."
        case 1: return "1 of your pieces is in danger."
        default: return "\(others) of your pieces are in danger."
        }
    }

    // MARK: Battle input

    func tap(_ square: Square) {
        guard isPlayersTurn else {
            // Still allow inspecting pieces while waiting.
            selected = board.pieces[square] == nil ? nil : square
            return
        }
        if let from = selected, highlightedTargets.contains(square) {
            let before = run
            guard play(Move(from: from, to: square)) else { return }
            undoState = before
            selected = nil
            refreshIntent()
        } else if board.pieces[square] != nil {
            selected = (selected == square) ? nil : square
        } else {
            selected = nil
        }
    }

    func undo() {
        guard canUndo, let previous = undoState else { return }
        run = previous
        resetTurn()
        refreshIntent()
        save()
    }

    func endTurn() {
        guard canEndTurn else { return }
        aiThinking = true
        selected = nil
        let snapshot = board, skill = run.enemySkill
        enemyTurn = Task {
            let move = await Task.detached(priority: .userInitiated) { AI.bestMove(in: snapshot, skill: skill) }.value
            // A short pause so the player can follow what happened.
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            if let move { play(move) }
            undoState = nil
            aiThinking = false
            refreshIntent()
        }
    }

    func restartBoard() {
        guard canRestart else { return }
        resetTurn()
        change { try $0.restartBoard() }
        refreshIntent()
    }

    // MARK: Build phase

    func attachReward(_ index: Int, to piece: Int) { attach { try $0.attachReward(index, toPiece: piece) } }
    func attachFromTray(_ index: Int, to piece: Int) { attach { try $0.attachFromTray(index, toPiece: piece) } }
    func removeBrick(_ index: Int, from piece: Int) { change { try $0.removeBrick(index, fromPiece: piece) } }
    func breakApart(_ piece: Int) { change { try $0.breakApart(piece: piece) } }
    func reroll() { change { try $0.reroll(pool: profile.unlockedBricks) } }

    func nextBoard() {
        resetTurn()
        change { try $0.startNextBoard(discardingTray: true) }
        refreshIntent()
    }

    // MARK: Paywall

    func continueAfterUnlock() {
        guard entitlements.isFullGameUnlocked else { return }
        change { try $0.continueAfterUnlock(pool: profile.unlockedBricks) }
    }

    func declineUnlock() { change { try $0.declineUnlock() } }

    // MARK: Internals

    private func attach(_ body: (inout RunState) throws -> Void) {
        if change(body) { snapCount += 1 }
    }

    /// Applies a change to the run and saves it. A change the rules refuse does nothing.
    @discardableResult
    private func change(_ body: (inout RunState) throws -> Void) -> Bool {
        var next = run
        do { try body(&next) } catch { return false }
        let ended = next.phase == .summary && run.phase != .summary
        run = next
        if ended { recordRun() } else { save() }
        return true
    }

    @discardableResult
    private func play(_ move: Move) -> Bool {
        var events: [Event] = []
        guard change({ events = try $0.play(move) }) else { return false }
        moveCount += 1
        if events.contains(where: { if case .captured = $0 { true } else { false } }) { captureCount += 1 }
        return true
    }

    private func recordRun() {
        hasRunInProgress = false
        isNewBest = profile.record(run)
        do {
            try store.save(profile)
            try store.deleteRun()
        } catch {
            log.error("Could not save the finished run: \(error)")
        }
    }

    private func save() {
        do { try store.save(run) } catch { log.error("Could not save the run: \(error)") }
    }

    private func resetTurn() {
        enemyTurn?.cancel()
        enemyTurn = nil
        undoState = nil
        selected = nil
        aiThinking = false
    }

    private func refreshIntent() {
        prediction?.cancel()
        predicted = nil
        isPredicting = false
        guard run.phase == .battle, board.outcome == .ongoing else {
            threatened = []
            return
        }
        // Also after the player's move, so they can see what it leaves open and press Undo.
        threatened = AI.threatenedSquares(in: board)
        guard board.turn == .player else { return }
        // The preview searches as deeply as the real move, so keep it off the main thread.
        isPredicting = true
        let snapshot = board, skill = run.enemySkill
        prediction = Task {
            let move = await Task.detached(priority: .userInitiated) {
                AI.predictedEnemyMove(in: snapshot, skill: skill)
            }.value
            guard !Task.isCancelled else { return }
            predicted = move
            isPredicting = false
        }
    }
}

extension BaseKind {
    var displayName: String { rawValue.capitalized }
}
