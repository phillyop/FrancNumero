import Foundation

// MARK: - Scene kinds and speed levels

/// One real-life situation. Only the phone scene exists so far; the others (prices, dates, time,
/// years) will be added as new cases, each with its own generator in `SceneFactory`.
enum SceneKind: String, CaseIterable, Codable, Identifiable {
    case phone

    var id: String { rawValue }

    var title: String {
        switch self {
        case .phone: return "Au téléphone"
        }
    }

    var gloss: String {
        switch self {
        case .phone: return "On the phone"
        }
    }

    /// A taste of what the scene sounds like, shown on its card.
    var specimen: String {
        switch self {
        case .phone: return "06 12 34 56 78"
        }
    }

    var promise: String {
        switch self {
        case .phone:
            return "Someone reads you their number the French way: in pairs, at speed. Listen, then write it down."
        }
    }

    var verb: String {
        switch self {
        case .phone: return "Écouter un numéro"
        }
    }

    /// The highest number the learner must have unlocked before this scene opens.
    var minimumUnlocked: Int {
        switch self {
        case .phone: return 19
        }
    }

    var lockReason: String {
        switch self {
        case .phone: return "Opens once you’ve unlocked 11 to 19."
        }
    }
}

/// The three speeds. Catching numbers at speed is the real skill, so a level is a speed.
enum SceneTier {
    static let count = 3
    /// A round must score at least this (out of 20) to open the next speed.
    static let passMark = 15

    static func name(_ tier: Int) -> String {
        switch tier {
        case 1: return "Lent"
        case 2: return "Normal"
        default: return "Rapide"
        }
    }

    /// Tune the speeds here. Rates run from 0 (slowest) to 1 (fastest); 0.5 is the voice's default.
    enum Tuning {
        static let slow: Float = 0.36
        static let normal: Float = 0.46
        static let fast: Float = 0.56
        /// Each "Pardon ?" slows the voice by this much, down to `floor`.
        static let pardonSlowdown: Float = 0.07
        static let floor: Float = 0.26
    }

    static func rate(_ tier: Int) -> Float {
        switch tier {
        case 1: return Tuning.slow
        case 2: return Tuning.normal
        default: return Tuning.fast
        }
    }
}

// MARK: - Items

/// A piece of what was said, for the feedback after an answer: "06" is "zéro six".
struct SceneChunk: Equatable {
    let text: String
    let words: String
}

/// One thing to hear and write down.
struct SceneItem: Equatable {
    let kind: SceneKind
    /// What is happening, in English, so you know why someone is telling you a number.
    let context: String
    /// What the French person says. Hidden until you answer or ask to see it.
    let spoken: String
    /// The digits that belong in each answer box ("06", "12", ...).
    let answers: [String]
    /// How it is said, piece by piece.
    let chunks: [SceneChunk]
    /// The number in each box when it is 10 to 99, so practice can feed the mastery chart.
    /// Nil where a box holds 0 to 9.
    let numbers: [Int?]

    var lengths: [Int] { answers.map { $0.count } }
}

// MARK: - Answer pad

/// The answer boxes and what has been typed into them. Digits fill the boxes in order.
struct PadState: Equatable {
    let lengths: [Int]
    private(set) var entries: [String]

    init(lengths: [Int]) {
        self.lengths = lengths
        self.entries = lengths.map { _ in "" }
    }

    /// The box being filled: the first one that isn't full. Nil when every box is full.
    var activeSlot: Int? {
        lengths.indices.first { entries[$0].count < lengths[$0] }
    }

    var isComplete: Bool { !lengths.isEmpty && activeSlot == nil }

    mutating func digit(_ value: Int) {
        guard (0...9).contains(value), let slot = activeSlot else { return }
        entries[slot].append(String(value))
    }

    /// Removes the last digit typed, stepping back into the previous box when needed.
    mutating func backspace() {
        guard let slot = entries.indices.last(where: { !entries[$0].isEmpty }) else { return }
        entries[slot].removeLast()
    }
}

// MARK: - Grading one item

struct SceneGrade: Equatable {
    /// Whether each box was right.
    let slotOK: [Bool]
    /// Marks earned, 0 to 4.
    let marks: Int
    /// True when a "Pardon ?" or a peek at the words was used.
    let helped: Bool

    var isCorrect: Bool { !slotOK.isEmpty && slotOK.allSatisfy { $0 } }
}

// MARK: - A round

/// Five items and a mark out of 20. The rules live here, with no UI in them.
///
/// - A clean first-listen answer is worth 4 marks.
/// - A partly right answer earns partial credit (four boxes of five is 3 marks).
/// - Each "Pardon ?" costs a mark, and slows the voice. There are two per item.
/// - Asking to see the words caps that item at 1 mark.
struct SceneRound: Equatable {
    static let maxPardons = 2
    static let marksPerItem = 4

    let kind: SceneKind
    let tier: Int
    let items: [SceneItem]

    private(set) var index = 0
    private(set) var results: [SceneGrade] = []
    private(set) var pardonsUsed = 0
    private(set) var peeked = false

    init(kind: SceneKind, tier: Int, items: [SceneItem]) {
        self.kind = kind
        self.tier = min(max(1, tier), SceneTier.count)
        self.items = items
    }

    var current: SceneItem? { items.indices.contains(index) ? items[index] : nil }
    var isFinished: Bool { index >= items.count }
    /// True once the current item has been checked.
    var hasAnswered: Bool { results.count > index }
    var pardonsLeft: Int { Self.maxPardons - pardonsUsed }

    /// How fast the voice should speak right now: this level's speed, slower after each Pardon.
    var rate: Float {
        let slowed = SceneTier.rate(tier) - SceneTier.Tuning.pardonSlowdown * Float(pardonsUsed)
        return max(SceneTier.Tuning.floor, slowed)
    }

    mutating func askPardon() -> Bool {
        guard !isFinished, !hasAnswered, pardonsUsed < Self.maxPardons else { return false }
        pardonsUsed += 1
        return true
    }

    mutating func peek() {
        guard !isFinished, !hasAnswered else { return }
        peeked = true
    }

    /// Checks the pad against the current item. Nil if there is nothing to check yet.
    mutating func submit(_ pad: PadState) -> SceneGrade? {
        guard let item = current, !hasAnswered, pad.isComplete else { return nil }
        let ok: [Bool] = item.answers.indices.map { slot in
            pad.entries.indices.contains(slot) && pad.entries[slot] == item.answers[slot]
        }
        let right = ok.filter { $0 }.count
        var marks = (Self.marksPerItem * right) / max(1, ok.count)
        marks = max(0, marks - pardonsUsed)
        if peeked { marks = min(marks, 1) }
        let grade = SceneGrade(slotOK: ok, marks: marks, helped: pardonsUsed > 0 || peeked)
        results.append(grade)
        return grade
    }

    /// Moves on to the next item. Only works once the current one has been checked.
    mutating func next() {
        guard hasAnswered else { return }
        index += 1
        pardonsUsed = 0
        peeked = false
    }

    var totalMarks: Int { results.reduce(0) { $0 + $1.marks } }

    /// The school-style mark out of 20.
    var grade: Int {
        guard !items.isEmpty else { return 0 }
        let possible = Double(items.count * Self.marksPerItem)
        return Int((Double(totalMarks) / possible * 20).rounded())
    }

    var passed: Bool { grade >= SceneTier.passMark }
}

// MARK: - Requests and rewards

struct SceneRoundRequest: Identifiable {
    let id = UUID()
    let kind: SceneKind
    let tier: Int
}

/// What banking a finished round gave the learner.
struct SceneReward: Equatable {
    let grade: Int
    let points: Int
    /// False for a bonus round (half points), true for the first page of the day.
    let isDaily: Bool
    let streak: Int
}
