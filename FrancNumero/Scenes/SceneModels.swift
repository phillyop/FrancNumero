import Foundation

// MARK: - Scene kinds and speed levels

/// One real-life situation. Phone numbers, prices, the clock and dates exist so far; others (famous years,
/// addresses) will be added as new cases, each with its own generator in `SceneFactory`.
enum SceneKind: String, CaseIterable, Codable, Identifiable {
    case phone
    case price
    case time
    case date

    var id: String { rawValue }

    var title: String {
        switch self {
        case .phone: return "Au téléphone"
        case .price: return "À la caisse"
        case .time: return "L’heure"
        case .date: return "Une date"
        }
    }

    var gloss: String {
        switch self {
        case .phone: return "On the phone"
        case .price: return "At the till"
        case .time: return "Telling the time"
        case .date: return "Dates"
        }
    }

    /// A taste of what the scene sounds like, shown on its card.
    var specimen: String {
        switch self {
        case .phone: return "06 12 34 56 78"
        case .price: return "12,50 €"
        case .time: return "15 h 35"
        case .date: return "14/12/2026"
        }
    }

    var promise: String {
        switch self {
        case .phone:
            return "Someone reads you their number the French way: in pairs, at speed. Listen, then write it down."
        case .price:
            return "The price comes inside a sentence, from a baguette to the rent. Write it down: euros, a comma, centimes."
        case .time:
            return "Times are said on the 24-hour clock, as on a station platform: quinze heures trente-cinq. Write the hour and the minutes."
        case .date:
            return "Dates come inside a sentence: le vingt-trois juillet. Write the day, tap the month, and later add the year."
        }
    }

    var verb: String {
        switch self {
        case .phone: return "Écouter un numéro"
        case .price: return "Écouter un prix"
        case .time: return "Écouter l’heure"
        case .date: return "Écouter une date"
        }
    }

    /// The highest number the learner must have unlocked before this scene opens.
    var minimumUnlocked: Int {
        switch self {
        case .phone: return 19
        case .price: return 19
        case .time: return 19
        case .date: return 19
        }
    }

    var lockReason: String {
        switch self {
        case .phone: return "Opens once you’ve unlocked 11 to 19."
        case .price: return "Opens once you’ve unlocked 11 to 19."
        case .time: return "Opens once you’ve unlocked 11 to 19."
        case .date: return "Opens once you’ve unlocked 11 to 19."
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

        /// "Pardon ?" says the sentence a piece at a time, with a real pause between the pieces.
        /// The first Pardon is slow; the second is slower and pauses longer.
        static let pardonRate: Float = 0.30
        static let pardonPause: TimeInterval = 0.6
        static let lastPardonRate: Float = 0.26
        static let lastPardonPause: TimeInterval = 1.0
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
    /// What the answer pad looks like for this item.
    let layout: PadState.Layout
    /// The sentence in pieces (the lead-in, then each part of the number), for "Pardon ?" to say slowly.
    let parts: [String]
}

// MARK: - Answer pad

/// The answer boxes and what has been typed into them.
struct PadState: Equatable {
    enum Layout: Equatable {
        /// Fixed boxes, each taking this many digits (a phone number is five pairs).
        case slots([Int])
        /// A price: euros (up to `maxEuros` digits), a comma, then exactly two digits of centimes.
        /// Typing no comma means no centimes (12 is 12,00).
        case price(maxEuros: Int)
        /// A date: two digits of day, a month tapped from its name, and (when the year is said)
        /// four digits of year. The month is stored as two digits, like "07".
        case date(year: Bool)
    }

    let layout: Layout
    private(set) var entries: [String]
    private(set) var hasComma = false

    init(layout: Layout) {
        self.layout = layout
        switch layout {
        case .slots(let lengths): entries = lengths.map { _ in "" }
        case .price: entries = ["", ""]
        case .date(let year): entries = year ? ["", "", ""] : ["", ""]
        }
    }

    init(lengths: [Int]) {
        self.init(layout: .slots(lengths))
    }

    /// The box being filled. Nil when every box is full.
    var activeSlot: Int? {
        switch layout {
        case .slots(let lengths):
            return lengths.indices.first { entries[$0].count < lengths[$0] }
        case .price:
            if !hasComma { return 0 }
            return entries[1].count < 2 ? 1 : nil
        case .date(let year):
            if entries[0].count < 2 { return 0 }
            if entries[1].isEmpty { return 1 }
            if year && entries[2].count < 4 { return 2 }
            return nil
        }
    }

    var isComplete: Bool {
        switch layout {
        case .slots(let lengths):
            return !lengths.isEmpty && activeSlot == nil
        case .price:
            return !entries[0].isEmpty && (!hasComma || entries[1].count == 2)
        case .date(let year):
            return entries[0].count == 2 && !entries[1].isEmpty && (!year || entries[2].count == 4)
        }
    }

    /// The answer as the grader reads it. A price typed without a comma has no centimes.
    var values: [String] {
        switch layout {
        case .slots: return entries
        case .price: return [entries[0], hasComma ? entries[1] : "00"]
        case .date: return entries
        }
    }

    /// Whether the comma key does anything right now.
    var acceptsComma: Bool {
        if case .price = layout { return !entries[0].isEmpty && !hasComma }
        return false
    }

    mutating func digit(_ value: Int) {
        guard (0...9).contains(value) else { return }
        switch layout {
        case .slots:
            guard let slot = activeSlot else { return }
            entries[slot].append(String(value))
        case .price(let maxEuros):
            if hasComma {
                if entries[1].count < 2 { entries[1].append(String(value)) }
            } else if entries[0].count < maxEuros, !(entries[0].isEmpty && value == 0) {
                entries[0].append(String(value))
            }
        case .date(let year):
            if entries[0].count < 2 {
                entries[0].append(String(value))
            } else if year, entries[2].count < 4, !(entries[2].isEmpty && value == 0) {
                entries[2].append(String(value))
            }
        }
    }

    /// Taps a month (1 to 12). Tapping another one changes it.
    mutating func selectMonth(_ month: Int) {
        guard case .date = layout, (1...12).contains(month) else { return }
        entries[1] = String(format: "%02ld", month)
    }

    mutating func comma() {
        guard acceptsComma else { return }
        hasComma = true
    }

    /// Removes the last thing typed: a digit, or the comma once the centimes are empty.
    mutating func backspace() {
        switch layout {
        case .slots:
            guard let slot = entries.indices.last(where: { !entries[$0].isEmpty }) else { return }
            entries[slot].removeLast()
        case .price:
            if hasComma {
                if entries[1].isEmpty { hasComma = false } else { entries[1].removeLast() }
            } else if !entries[0].isEmpty {
                entries[0].removeLast()
            }
        case .date:
            guard let slot = entries.indices.last(where: { !entries[$0].isEmpty }) else { return }
            if slot == 1 { entries[1] = "" } else { entries[slot].removeLast() }
        }
    }
}

// MARK: - Grading one item

struct SceneGrade: Equatable {
    /// Whether each box was right.
    let slotOK: [Bool]
    /// Marks earned, 0 to 4.
    let marks: Int
    /// True when a "Pardon ?", a peek at the words, or reading along was involved.
    let helped: Bool

    var isCorrect: Bool { !slotOK.isEmpty && slotOK.allSatisfy { $0 } }
}

// MARK: - How a sentence is played

enum ScenePlayback: Equatable {
    /// The whole sentence in one go, at this speed.
    case sentence(rate: Float)
    /// A piece at a time, with a pause (in seconds) after each piece.
    case parts(rate: Float, pause: TimeInterval)
}

// MARK: - A round

/// Five items and a mark out of 20. The rules live here, with no UI in them.
///
/// - A clean first-listen answer is worth 4 marks.
/// - A partly right answer earns partial credit (four boxes of five is 3 marks).
/// - Each "Pardon ?" costs a mark, and says the sentence slowly a piece at a time. There are two per item.
/// - Asking to see the words caps that item at 1 mark. At Lent the words can be shown from the start
///   ("read along") for learners new to French; that costs no marks, but doesn't count as a clean listen.
struct SceneRound: Equatable {
    static let maxPardons = 2
    static let marksPerItem = 4

    let kind: SceneKind
    let tier: Int
    let items: [SceneItem]
    /// True when the French is on screen from the start of every item.
    let readAlong: Bool
    /// The words are shown as an accessibility setting. Unlike read-along, this never counts as help.
    let transcript: Bool

    private(set) var index = 0
    private(set) var results: [SceneGrade] = []
    private(set) var pardonsUsed = 0
    private(set) var peeked = false
    /// Across the whole round, for the daily quest.
    private(set) var totalPardons = 0
    private(set) var anyPeek = false

    init(kind: SceneKind, tier: Int, items: [SceneItem], readAlong: Bool = false, transcript: Bool = false) {
        self.kind = kind
        self.tier = min(max(1, tier), SceneTier.count)
        self.items = items
        self.readAlong = readAlong
        self.transcript = transcript
    }

    /// The numbers (10 to 99) in boxes that were wrong, across the round, for a revision page.
    var missedNumbers: [Int] {
        zip(items, results).flatMap { item, result in
            item.numbers.enumerated().compactMap { slot, number -> Int? in
                guard let number, result.slotOK.indices.contains(slot), !result.slotOK[slot] else { return nil }
                return number
            }
        }
    }

    var current: SceneItem? { items.indices.contains(index) ? items[index] : nil }
    var isFinished: Bool { index >= items.count }
    /// True once the current item has been checked.
    var hasAnswered: Bool { results.count > index }
    var pardonsLeft: Int { Self.maxPardons - pardonsUsed }

    /// How the sentence should be played right now: at this level's speed at first, then a piece at a
    /// time and slower after each Pardon.
    var playback: ScenePlayback {
        switch pardonsUsed {
        case 0: return .sentence(rate: SceneTier.rate(tier))
        case 1: return .parts(rate: SceneTier.Tuning.pardonRate, pause: SceneTier.Tuning.pardonPause)
        default: return .parts(rate: SceneTier.Tuning.lastPardonRate, pause: SceneTier.Tuning.lastPardonPause)
        }
    }

    mutating func askPardon() -> Bool {
        guard !isFinished, !hasAnswered, pardonsUsed < Self.maxPardons else { return false }
        pardonsUsed += 1
        totalPardons += 1
        return true
    }

    mutating func peek() {
        guard !isFinished, !hasAnswered else { return }
        peeked = true
        anyPeek = true
    }

    /// Checks the pad against the current item. Nil if there is nothing to check yet.
    mutating func submit(_ pad: PadState) -> SceneGrade? {
        guard let item = current, !hasAnswered, pad.isComplete else { return nil }
        let typed = pad.values
        let ok: [Bool] = item.answers.indices.map { slot in
            typed.indices.contains(slot) && typed[slot] == item.answers[slot]
        }
        let right = ok.filter { $0 }.count
        var marks = (Self.marksPerItem * right) / max(1, ok.count)
        marks = max(0, marks - pardonsUsed)
        if peeked { marks = min(marks, 1) }
        let grade = SceneGrade(slotOK: ok, marks: marks, helped: pardonsUsed > 0 || peeked || readAlong)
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
    /// Bonus points from finishing the daily quest with this round (0 if it didn't).
    var questReward = 0
}
