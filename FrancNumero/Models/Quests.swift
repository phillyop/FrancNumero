import Foundation

// MARK: - The daily quest (le devoir du jour)
//
// One optional quest a day. It never touches the streak; it is an extra reason to come back.
// Everything here is pure, so it can be tested without the app: picking the day's quest, and deciding
// how an event (a finished page, an answer, a scene round) moves it forward.

enum QuestKind: String, Codable, CaseIterable {
    /// Finish a page without a single rature.
    case cleanPage
    /// Finish a page marked 16 or more out of 20.
    case highMark
    /// Finish two pages in a day.
    case twoPages
    /// Get your three shakiest numbers right first try.
    case weakNumbers
    /// Write ten numbers you hear.
    case listening
    /// Finish a round in a scene.
    case sceneRound
    /// Score 15 out of 20 in a scene round.
    case sceneHighMark
    /// Finish a scene round without a Pardon.
    case sceneNoPardon
}

/// Today's quest and how far along it is. Saved with the profile (phase 2).
struct QuestRecord: Codable, Equatable {
    let day: String
    let kind: QuestKind
    /// How much has to be done.
    let target: Int
    var progress = 0
    /// For the weak-numbers quest: the numbers to get right, fixed when the quest was set.
    var numbers: [Int]
    /// For the weak-numbers quest: which of them have been got right so far.
    var hit: [Int] = []
    /// True once the reward has been paid, so it can only be paid once.
    var rewarded = false

    var isDone: Bool { progress >= target }

    init(day: String, kind: QuestKind, target: Int, numbers: [Int] = []) {
        self.day = day
        self.kind = kind
        self.target = target
        self.numbers = numbers
    }

    private enum CodingKeys: String, CodingKey {
        case day, kind, target, progress, numbers, hit, rewarded
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        day = try c.decode(String.self, forKey: .day)
        kind = try c.decode(QuestKind.self, forKey: .kind)
        target = try c.decode(Int.self, forKey: .target)
        progress = try c.decodeIfPresent(Int.self, forKey: .progress) ?? 0
        numbers = try c.decodeIfPresent([Int].self, forKey: .numbers) ?? []
        hit = try c.decodeIfPresent([Int].self, forKey: .hit) ?? []
        rewarded = try c.decodeIfPresent(Bool.self, forKey: .rewarded) ?? false
    }

    /// What the card says.
    var task: String {
        switch kind {
        case .cleanPage:
            return "Write a page with no ratures."
        case .highMark:
            return "Score \(QuestRules.pageMarkNeeded) or more out of 20 on a page."
        case .twoPages:
            return "Write two pages today."
        case .weakNumbers:
            let list = numbers.map(String.init).joined(separator: ", ")
            return "Get these numbers right first try: \(list)."
        case .listening:
            return "Write down \(QuestRules.listeningTarget) numbers you hear."
        case .sceneRound:
            return "Finish a round in the Scènes tab."
        case .sceneHighMark:
            return "Score \(QuestRules.sceneMarkNeeded) out of 20 in a scene round."
        case .sceneNoPardon:
            return "Finish a scene round without a single Pardon."
        }
    }
}

// MARK: - Events and rules

/// Something that happened in the app that a quest might care about.
enum QuestEvent: Equatable {
    /// A page was finished (not torn).
    case page(grade: Int, ratures: Int)
    /// One answer was recorded.
    case answer(number: Int, kind: ExerciseKind, outcome: Outcome)
    /// A scene round was finished.
    case sceneRound(grade: Int, pardons: Int, peeked: Bool)
}

enum QuestRules {
    /// Bonus points for finishing the day's quest.
    static let rewardPoints = 30
    static let pageMarkNeeded = 16
    static let sceneMarkNeeded = 15
    static let listeningTarget = 10
    /// The exercises where you hear French and write something down.
    static let hearingKinds: Set<ExerciseKind> = [.listen, .dictation, .transcribe]

    /// Moves a quest forward for one event. A finished quest doesn't change.
    static func apply(_ event: QuestEvent, to record: QuestRecord) -> QuestRecord {
        guard !record.isDone else { return record }
        var r = record

        switch (record.kind, event) {
        case (.cleanPage, .page(_, let ratures)):
            if ratures == 0 { r.progress = r.target }

        case (.highMark, .page(let grade, _)):
            if grade >= pageMarkNeeded { r.progress = r.target }

        case (.twoPages, .page):
            r.progress += 1

        case (.weakNumbers, .answer(let number, let kind, let outcome)):
            guard outcome == .first, kind != .intro, kind != .spelling,
                  r.numbers.contains(number), !r.hit.contains(number) else { return r }
            r.hit.append(number)
            r.progress = r.hit.count

        case (.listening, .answer(_, let kind, let outcome)):
            guard hearingKinds.contains(kind), outcome != .failed else { return r }
            r.progress += 1

        case (.sceneRound, .sceneRound):
            r.progress = r.target

        case (.sceneHighMark, .sceneRound(let grade, _, _)):
            if grade >= sceneMarkNeeded { r.progress = r.target }

        case (.sceneNoPardon, .sceneRound(_, let pardons, let peeked)):
            if pardons == 0 && !peeked { r.progress = r.target }

        default:
            break
        }

        r.progress = min(r.progress, r.target)
        return r
    }
}

// MARK: - Choosing the day's quest

/// What the planner needs to know about the learner today.
struct QuestContext: Equatable {
    /// The Scènes tab is open (11 to 19 unlocked).
    var scenesOpen: Bool
    /// A French voice is installed, so listening exercises exist.
    var voiceAvailable: Bool
    /// The shakiest numbers the learner has seen, worst first (up to three).
    var shakiest: [Int]
}

enum QuestPlanner {
    /// The quests that make sense for this learner today.
    static func eligible(_ context: QuestContext) -> [QuestKind] {
        QuestKind.allCases.filter { kind in
            switch kind {
            case .cleanPage, .highMark, .twoPages: return true
            case .weakNumbers: return context.shakiest.count >= 3
            case .listening: return context.voiceAvailable
            case .sceneRound, .sceneHighMark: return context.scenesOpen
            case .sceneNoPardon: return context.scenesOpen && context.voiceAvailable
            }
        }
    }

    /// FNV-1a. Swift's own `hashValue` changes on every launch, so it can't pick the same quest twice.
    static func stableHash(_ text: String) -> UInt64 {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return hash
    }

    /// The kind of quest for a day. It depends only on the date and what is open, never on the clock,
    /// so the app and (later) the widget agree. It avoids repeating yesterday's kind.
    static func kind(for day: String, context: QuestContext, avoiding yesterday: QuestKind?) -> QuestKind {
        var options = eligible(context)
        if let yesterday, options.count > 1 {
            options.removeAll { $0 == yesterday }
        }
        return options[Int(stableHash(day) % UInt64(options.count))]
    }

    static func makeQuest(day: String, context: QuestContext, avoiding yesterday: QuestKind?) -> QuestRecord {
        let kind = Self.kind(for: day, context: context, avoiding: yesterday)
        switch kind {
        case .twoPages:
            return QuestRecord(day: day, kind: kind, target: 2)
        case .listening:
            return QuestRecord(day: day, kind: kind, target: QuestRules.listeningTarget)
        case .weakNumbers:
            let numbers = Array(context.shakiest.prefix(3))
            return QuestRecord(day: day, kind: kind, target: numbers.count, numbers: numbers)
        case .cleanPage, .highMark, .sceneRound, .sceneHighMark, .sceneNoPardon:
            return QuestRecord(day: day, kind: kind, target: 1)
        }
    }

    /// The numbers worth practising: seen, but not yet solid. The ones that have been in the lowest box
    /// and missed most come first.
    static func shakiest(records: [MasteryRecord], unlocked: [Int], count: Int = 3) -> [Int] {
        let candidates = unlocked.filter { number in
            guard records.indices.contains(number) else { return false }
            let record = records[number]
            return record.seen > 0 && (record.level == .shaky || record.level == .learning)
        }
        let ranked = candidates.sorted { a, b in
            let ra = records[a]
            let rb = records[b]
            if ra.box != rb.box { return ra.box < rb.box }
            if ra.misses != rb.misses { return ra.misses > rb.misses }
            return a < b
        }
        return Array(ranked.prefix(count))
    }
}

// MARK: - The log of quests

/// The saved quests, one per day, newest last. Pure functions, so the lifecycle can be tested.
enum QuestLog {
    static let limit = 120

    static func quest(on day: String, in log: [QuestRecord]) -> QuestRecord? {
        log.last { $0.day == day }
    }

    /// Adds the quest for `day` if there isn't one yet. The context is only worked out when it is needed.
    static func ensuring(_ log: [QuestRecord], day: String, yesterday: String,
                         context: @autoclosure () -> QuestContext) -> [QuestRecord] {
        guard quest(on: day, in: log) == nil else { return log }
        let avoid = quest(on: yesterday, in: log)?.kind
        var next = log
        next.append(QuestPlanner.makeQuest(day: day, context: context(), avoiding: avoid))
        if next.count > limit { next.removeFirst(next.count - limit) }
        return next
    }

    /// The quests from `day` onwards, for the widget and reminders. Later days are what `ensuring`
    /// will pick if the app isn't opened before then; opening it rebuilds this list.
    static func upcoming(_ log: [QuestRecord], from day: String, days: Int,
                         context: QuestContext) -> [QuestRecord] {
        let first = quest(on: day, in: log) ?? QuestPlanner.makeQuest(
            day: day, context: context, avoiding: quest(on: DayKey.adding(-1, to: day), in: log)?.kind)
        var list = [first]
        for offset in 1..<max(1, days) {
            // Only the next day has a logged "yesterday" to avoid.
            list.append(QuestPlanner.makeQuest(day: DayKey.adding(offset, to: day), context: context,
                                               avoiding: offset == 1 ? first.kind : nil))
        }
        return list
    }

    /// Moves the quest for `day` forward. The reward is paid the first time the quest is finished.
    static func applying(_ event: QuestEvent, to log: [QuestRecord], day: String) -> (log: [QuestRecord], paid: Int) {
        guard let index = log.lastIndex(where: { $0.day == day }) else { return (log, 0) }
        var quest = QuestRules.apply(event, to: log[index])
        guard quest != log[index] else { return (log, 0) }
        var paid = 0
        if quest.isDone && !quest.rewarded {
            quest.rewarded = true
            paid = QuestRules.rewardPoints
        }
        var next = log
        next[index] = quest
        return (next, paid)
    }
}

// MARK: - Helpers for the screens

extension QuestKind {
    /// Whether the quest is done in the Scènes tab rather than on a page.
    var usesScenes: Bool {
        switch self {
        case .sceneRound, .sceneHighMark, .sceneNoPardon: return true
        case .cleanPage, .highMark, .twoPages, .weakNumbers, .listening: return false
        }
    }
}

extension QuestRecord {
    /// The task in a few words, for the widget and reminders.
    var shortTask: String {
        let count = progress > 0 && target > 1 ? " (\(progress)/\(target))" : ""
        switch kind {
        case .cleanPage: return "a page with no ratures"
        case .highMark: return "score \(QuestRules.pageMarkNeeded)+ on a page"
        case .twoPages: return "two pages today" + count
        case .weakNumbers: return "first try: " + numbers.filter { !hit.contains($0) }.map(String.init).joined(separator: ", ")
        case .listening: return "write \(target) numbers you hear" + count
        case .sceneRound: return "finish a scene round"
        case .sceneHighMark: return "\(QuestRules.sceneMarkNeeded)+ in a scene round"
        case .sceneNoPardon: return "a scene round, no Pardon"
        }
    }

    /// The numbers a shaky-numbers quest is still waiting for. A daily page must include these.
    var pendingNumbers: [Int] {
        guard kind == .weakNumbers, !isDone else { return [] }
        return numbers.filter { !hit.contains($0) }
    }

    /// How far along the quest is, from 0 to 1.
    var fraction: Double {
        guard target > 0 else { return 0 }
        return min(1, Double(progress) / Double(target))
    }
}
