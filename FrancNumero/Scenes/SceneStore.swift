import Foundation

// MARK: - Saved progress

/// How far the learner has got in one scene.
struct SceneProgress: Codable, Equatable {
    /// Best mark out of 20 at each speed (Lent, Normal, Rapide).
    var best: [Int] = [0, 0, 0]
    var rounds = 0
    var lastDay: String?

    init() {}

    private enum CodingKeys: String, CodingKey { case best, rounds, lastDay }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        var saved = try c.decodeIfPresent([Int].self, forKey: .best) ?? []
        while saved.count < SceneTier.count { saved.append(0) }
        best = Array(saved.prefix(SceneTier.count))
        rounds = try c.decodeIfPresent(Int.self, forKey: .rounds) ?? 0
        lastDay = try c.decodeIfPresent(String.self, forKey: .lastDay)
    }
}

/// Everything the Scènes tab saves. Kept apart from the main profile so the two can't disturb each other.
struct SceneData: Codable, Equatable {
    var version = 1
    var progress: [String: SceneProgress] = [:]
    /// Show the French on screen while listening at Lent. On by default, because a beginner needs it.
    var readAlong = true

    init() {}

    private enum CodingKeys: String, CodingKey { case version, progress, readAlong }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        progress = try c.decodeIfPresent([String: SceneProgress].self, forKey: .progress) ?? [:]
        readAlong = try c.decodeIfPresent(Bool.self, forKey: .readAlong) ?? true
    }

    /// The highest speed that is open. Lent is always open; passing a speed opens the next one.
    func unlockedTier(for kind: SceneKind) -> Int {
        let best = progress[kind.rawValue]?.best ?? [0, 0, 0]
        var tier = 1
        while tier < SceneTier.count, best.indices.contains(tier - 1), best[tier - 1] >= SceneTier.passMark {
            tier += 1
        }
        return tier
    }

    /// Records a finished round. Returns true when it passed a speed for the first time and so
    /// opened the next one.
    mutating func record(kind: SceneKind, tier: Int, grade: Int, day: String) -> Bool {
        let t = min(max(1, tier), SceneTier.count)
        var entry = progress[kind.rawValue] ?? SceneProgress()
        let before = entry.best[t - 1]
        entry.best[t - 1] = max(before, grade)
        entry.rounds += 1
        entry.lastDay = day
        progress[kind.rawValue] = entry
        return t < SceneTier.count && before < SceneTier.passMark && grade >= SceneTier.passMark
    }
}

// MARK: - The store

@MainActor
final class SceneStore: ObservableObject {
    @Published private(set) var data: SceneData
    /// Set to start a round; the Scènes tab presents it full screen.
    @Published var roundRequest: SceneRoundRequest?

    static let storageKey = "francnumero.scenes.v1"
    /// Saved data that could not be read is parked here instead of being overwritten.
    static let unreadableKey = "francnumero.scenes.unreadable"
    /// The progress that was replaced by the last restore from a backup.
    static let beforeRestoreKey = "francnumero.scenes.beforerestore"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.data = Self.load(from: defaults)
    }

    /// Same safety as the main profile: unreadable data is copied aside before a blank one is used.
    static func load(from defaults: UserDefaults = .standard) -> SceneData {
        guard let raw = defaults.data(forKey: storageKey) else { return SceneData() }
        if let decoded = try? JSONDecoder().decode(SceneData.self, from: raw) { return decoded }
        if defaults.data(forKey: unreadableKey) == nil {
            defaults.set(raw, forKey: unreadableKey)
        }
        return SceneData()
    }

    func progress(for kind: SceneKind) -> SceneProgress {
        data.progress[kind.rawValue] ?? SceneProgress()
    }

    func unlockedTier(for kind: SceneKind) -> Int {
        data.unlockedTier(for: kind)
    }

    /// Saves a finished round. Returns true if it opened the next speed.
    @discardableResult
    func record(kind: SceneKind, tier: Int, grade: Int, day: String) -> Bool {
        var next = data
        let opened = next.record(kind: kind, tier: tier, grade: grade, day: day)
        data = next
        save()
        return opened
    }

    /// Forgets best marks, opened speeds and scene settings (used by "Reset all progress").
    func reset() {
        data = SceneData()
        save()
    }

    /// Swaps in the scenes from a backup, keeping the current ones aside first.
    func replace(with restored: SceneData) {
        if let raw = try? JSONEncoder().encode(data) { defaults.set(raw, forKey: Self.beforeRestoreKey) }
        data = restored
        save()
    }

    func setReadAlong(_ on: Bool) {
        var next = data
        next.readAlong = on
        data = next
        save()
    }

    private func save() {
        if let raw = try? JSONEncoder().encode(data) {
            defaults.set(raw, forKey: Self.storageKey)
        }
    }
}
