import GameCore

/// What the player keeps between runs.
public struct Profile: Codable, Sendable, Equatable {
    public static let currentSchemaVersion = 1

    public var schemaVersion = Profile.currentSchemaVersion
    public private(set) var bestScore = 0
    /// Most boards cleared in one run.
    public private(set) var bestBoard = 0
    /// The reward pool. All 8 starter bricks are unlocked from the start.
    public var unlockedBricks: [BrickKind] = BrickKind.allCases

    public init() {}

    /// Records a finished run. Returns true if it set a new best score.
    @discardableResult
    public mutating func record(_ run: RunState) -> Bool {
        bestBoard = max(bestBoard, run.stats.boardsCleared)
        guard run.score > bestScore else { return false }
        bestScore = run.score
        return true
    }
}
