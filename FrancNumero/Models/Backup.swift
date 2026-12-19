import Foundation

/// A single file holding everything the app saves, so progress survives deleting the app or
/// changing phone. Plain JSON: the learner can open it, and nothing in it leaves the phone unless
/// they share it themselves.
struct Backup: Codable {
    static let format = "FrancNumero backup"
    static let currentVersion = 1

    enum Failure: Error, Equatable {
        case notABackup
        case madeByNewerApp
    }

    var format = Backup.format
    var version = Backup.currentVersion
    /// When it was made, e.g. 2026-12-15T09:30:00Z.
    var exported: String
    var profile: AppData
    var scenes: SceneData

    private struct Header: Decodable {
        var format: String
        var version: Int
    }

    static func encode(profile: AppData, scenes: SceneData, now: Date = Date()) throws -> Data {
        let backup = Backup(exported: ISO8601DateFormatter().string(from: now), profile: profile, scenes: scenes)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(backup)
    }

    /// Reads a backup, or says why it can't. Nothing is changed by reading.
    static func decode(_ data: Data) throws -> Backup {
        guard let header = try? JSONDecoder().decode(Header.self, from: data), header.format == Backup.format else {
            throw Failure.notABackup
        }
        guard header.version <= currentVersion else { throw Failure.madeByNewerApp }
        guard let backup = try? JSONDecoder().decode(Backup.self, from: data) else { throw Failure.notABackup }
        return backup
    }

    /// The file name used when sharing, e.g. FrancNumero-backup-2026-12-15.json.
    static func fileName(day: String) -> String { "FrancNumero-backup-\(day).json" }

    /// One line for the "Restore this backup?" question.
    var summary: String {
        let days = profile.completedDays.count
        return "\(days) \(days == 1 ? "day" : "days") written, \(profile.points) points"
    }
}
