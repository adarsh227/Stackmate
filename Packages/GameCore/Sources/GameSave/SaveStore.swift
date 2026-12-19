import Foundation
import GameCore

public enum SaveError: Error, Equatable {
    /// Written by a newer version of the app.
    case tooNew(Int)
    case missingMigration(from: Int)
    case notASaveFile
}

/// Reads and writes run.json and profile.json. See docs/architecture.md, section 8.
public struct SaveStore: Sendable {
    public let directory: URL

    /// Application Support, the app's private folder.
    public static func standard() -> SaveStore {
        SaveStore(directory: .applicationSupportDirectory.appending(path: "Stackmate"))
    }

    public init(directory: URL) { self.directory = directory }

    var runURL: URL { directory.appending(path: "run.json") }
    var profileURL: URL { directory.appending(path: "profile.json") }

    // MARK: Run

    /// The saved run, or nil if there is none or it can't be read.
    public func loadRun() -> RunState? {
        load(RunState.self, from: runURL, version: RunState.currentSchemaVersion, migrations: Self.runMigrations)
    }

    public func save(_ run: RunState) throws { try write(run, to: runURL) }

    public func deleteRun() throws {
        guard FileManager.default.fileExists(atPath: runURL.path) else { return }
        try FileManager.default.removeItem(at: runURL)
    }

    // MARK: Profile

    public func loadProfile() -> Profile {
        load(Profile.self, from: profileURL, version: Profile.currentSchemaVersion,
             migrations: Self.profileMigrations) ?? Profile()
    }

    public func save(_ profile: Profile) throws { try write(profile, to: profileURL) }

    // MARK: Migration

    typealias Migration = @Sendable ([String: Any]) throws -> [String: Any]

    /// Key N upgrades a file from version N to N + 1. Add one whenever a schema version goes up.
    static let runMigrations: [Int: Migration] = [:]
    static let profileMigrations: [Int: Migration] = [:]

    private struct Header: Decodable { let schemaVersion: Int }

    static func decode<T: Decodable>(_ type: T.Type, from data: Data, version: Int,
                                     migrations: [Int: Migration]) throws -> T {
        let found = try JSONDecoder().decode(Header.self, from: data).schemaVersion
        if found == version { return try JSONDecoder().decode(type, from: data) }
        guard found < version else { throw SaveError.tooNew(found) }

        guard var json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw SaveError.notASaveFile
        }
        for step in found..<version {
            guard let migrate = migrations[step] else { throw SaveError.missingMigration(from: step) }
            json = try migrate(json)
            json["schemaVersion"] = step + 1
        }
        return try JSONDecoder().decode(type, from: JSONSerialization.data(withJSONObject: json))
    }

    // MARK: Files

    private func write(_ value: some Encodable, to url: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONEncoder().encode(value).write(to: url, options: .atomic)
    }

    private func load<T: Decodable>(_ type: T.Type, from url: URL, version: Int,
                                    migrations: [Int: Migration]) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        do {
            return try Self.decode(type, from: data, version: version, migrations: migrations)
        } catch {
            // Keep the unreadable file beside the new one instead of overwriting it.
            let aside = url.deletingPathExtension().appendingPathExtension("unreadable.json")
            _ = try? FileManager.default.removeItem(at: aside)
            try? FileManager.default.moveItem(at: url, to: aside)
            return nil
        }
    }
}
