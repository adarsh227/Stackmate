import Foundation
import Testing
import GameCore
@testable import GameSave

private func withStore(_ body: (SaveStore) throws -> Void) throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: "stackmate-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: folder) }
    try body(SaveStore(directory: folder))
}

@Test func runRoundTripsMidBoard() throws {
    try withStore { store in
        #expect(store.loadRun() == nil)
        var run = RunState(seed: .max)
        let move = try #require(AI.bestMove(in: run.board))
        try run.play(move)
        try store.save(run)
        let loaded = try #require(store.loadRun())
        #expect(loaded == run)

        // A loaded run carries on exactly like the original.
        var a = run, b = loaded
        let reply = try #require(AI.bestMove(in: a.board))
        try a.play(reply)
        try b.play(reply)
        #expect(a == b)

        try store.deleteRun()
        #expect(store.loadRun() == nil)
        try store.deleteRun()
    }
}

@Test func profileRoundTripsAndKeepsTheBest() throws {
    try withStore { store in
        var profile = store.loadProfile()
        #expect(profile == Profile())
        #expect(profile.unlockedBricks.count == 8)
        var run = RunState(seed: 1)
        while run.stats.tallestStack == 0 { run = RunState(seed: run.seed + 1) }
        let first = profile.record(run), again = profile.record(run)
        #expect(first && !again)
        try store.save(profile)
        #expect(store.loadProfile() == profile)
        #expect(store.loadProfile().bestScore == run.score)
    }
}

@Test func damagedSaveIsSetAside() throws {
    try withStore { store in
        try store.save(RunState(seed: 1))
        try Data("{ not json".utf8).write(to: store.runURL)
        #expect(store.loadRun() == nil)
        let files = try FileManager.default.contentsOfDirectory(atPath: store.directory.path)
        #expect(files == ["run.unreadable.json"])
    }
}

private struct Sample: Codable, Equatable { var schemaVersion: Int; var total: Int; var seed: UInt64 }

@Test func oldFilesAreMigratedStepByStep() throws {
    let old = Data(#"{"schemaVersion":1,"score":5,"seed":18446744073709551615}"#.utf8)
    let migrations: [Int: SaveStore.Migration] = [
        1: { var json = $0; json["points"] = json.removeValue(forKey: "score"); return json },
        2: { var json = $0; json["total"] = json.removeValue(forKey: "points"); return json }
    ]
    let sample = try SaveStore.decode(Sample.self, from: old, version: 3, migrations: migrations)
    #expect(sample == Sample(schemaVersion: 3, total: 5, seed: .max))
    #expect(throws: SaveError.missingMigration(from: 1)) {
        try SaveStore.decode(Sample.self, from: old, version: 2, migrations: [:])
    }
    #expect(throws: SaveError.tooNew(1)) {
        try SaveStore.decode(Sample.self, from: old, version: 0, migrations: [:])
    }
}
