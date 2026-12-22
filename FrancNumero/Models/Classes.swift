import Foundation

/// Classes and exams. Your class follows what you can do: chapters cleared in primaire, then exams in
/// collège. Everything here is pure, so it can be tested without launching the app.

// MARK: - Mentions

/// The grade on a passed exam, as French exams are graded.
enum Mention: Int, Comparable, Codable {
    case passable = 1, assezBien, bien, tresBien

    static func < (lhs: Mention, rhs: Mention) -> Bool { lhs.rawValue < rhs.rawValue }

    /// Nil below the pass mark.
    static func forGrade(_ grade: Int) -> Mention? {
        switch grade {
        case 16...: return .tresBien
        case 14...: return .bien
        case 12...: return .assezBien
        case 10...: return .passable
        default: return nil
        }
    }

    var title: String {
        switch self {
        case .passable: return "Passable"
        case .assezBien: return "Assez bien"
        case .bien: return "Bien"
        case .tresBien: return "Très bien"
        }
    }
}

// MARK: - Classes

enum SchoolClass: String, CaseIterable, Codable {
    case cp = "CP", ce1 = "CE1", ce2 = "CE2", cm1 = "CM1", cm2 = "CM2"
    case sixieme = "6e", cinquieme = "5e", quatrieme = "4e", troisieme = "3e"

    enum Stage { case primaire, college }

    var stage: Stage {
        switch self {
        case .cp, .ce1, .ce2, .cm1, .cm2: return .primaire
        default: return .college
        }
    }

    /// The scene this class is about (collège only).
    var scene: SceneKind? {
        switch self {
        case .sixieme: return .phone
        case .cinquieme: return .price
        case .quatrieme: return .time
        case .troisieme: return .date
        default: return nil
        }
    }

    var fullName: String {
        switch self {
        case .cp: return "Cours préparatoire"
        case .ce1: return "Cours élémentaire 1"
        case .ce2: return "Cours élémentaire 2"
        case .cm1: return "Cours moyen 1"
        case .cm2: return "Cours moyen 2"
        case .sixieme: return "Sixième"
        case .cinquieme: return "Cinquième"
        case .quatrieme: return "Quatrième"
        case .troisieme: return "Troisième"
        }
    }

    /// The exam you sit to leave this class. CP to CM1 are left by clearing chapters instead.
    var leavingExam: ExamID? {
        switch self {
        case .cm2: return .entree
        case .sixieme: return .sixieme
        case .cinquieme: return .cinquieme
        case .quatrieme: return .quatrieme
        case .troisieme: return .brevet
        default: return nil
        }
    }

    var next: SchoolClass? {
        guard let i = Self.allCases.firstIndex(of: self), i + 1 < Self.allCases.count else { return nil }
        return Self.allCases[i + 1]
    }
}

// MARK: - Exams

enum ExamID: String, CaseIterable, Codable {
    case entree
    case sixieme = "6e"
    case cinquieme = "5e"
    case quatrieme = "4e"
    case brevet

    var title: String {
        switch self {
        case .entree: return "entrance exam for 6e"
        case .sixieme: return "6e exam"
        case .cinquieme: return "5e exam"
        case .quatrieme: return "4e exam"
        case .brevet: return "brevet"
        }
    }

    var previous: ExamID? {
        guard let i = Self.allCases.firstIndex(of: self), i > 0 else { return nil }
        return Self.allCases[i - 1]
    }

    struct SceneRoundPlan: Equatable {
        let kind: SceneKind
        let tier: Int
    }

    enum Plan: Equatable {
        /// Ten questions, one try each, on the numbers (the entrance exam).
        case numbers(questions: Int)
        /// Scene rounds, played one after another.
        case rounds([SceneRoundPlan])
    }

    var plan: Plan {
        switch self {
        case .entree: return .numbers(questions: 10)
        case .sixieme: return .rounds([SceneRoundPlan(kind: .phone, tier: 2), SceneRoundPlan(kind: .phone, tier: 3)])
        case .cinquieme: return .rounds([SceneRoundPlan(kind: .price, tier: 2), SceneRoundPlan(kind: .price, tier: 3)])
        case .quatrieme: return .rounds([SceneRoundPlan(kind: .time, tier: 2), SceneRoundPlan(kind: .time, tier: 3)])
        case .brevet:
            return .rounds([SceneRoundPlan(kind: .phone, tier: 2), SceneRoundPlan(kind: .price, tier: 3),
                            SceneRoundPlan(kind: .time, tier: 2), SceneRoundPlan(kind: .date, tier: 3)])
        }
    }
}

struct ExamResult: Codable, Equatable {
    /// The best grade out of 20 over all sittings.
    var best = 0
    var sittings = 0
    /// The day it was first passed.
    var passedOn: String?
    /// Passed by credit, not by sitting it (learners who had cleared every chapter before classes began).
    var credit = false

    var isPassed: Bool { credit || passedOn != nil }
    var mention: Mention? { Mention.forGrade(best) }
}

struct ExamOutcome: Equatable {
    let grade: Int
    let passed: Bool
    /// The first time this exam was passed.
    let firstPass: Bool
    let mention: Mention?
    /// This sitting raised the best mention.
    let improvedMention: Bool
    /// This sitting beat the best grade so far.
    var newBest = false
}

/// The bac blanc: a repeatable practice for learners who have passed the brevet. It gives a score
/// to beat, not a class.
struct BacBlanc: Codable, Equatable {
    var best = 0
    var sittings = 0
}

struct ClassStanding: Equatable {
    /// Nil once the brevet is passed.
    let current: SchoolClass?
    let graduated: Bool
    /// The exam that leaves the current class, if there is one.
    let nextExam: ExamID?
}

enum ExamEligibility: Equatable {
    case ready
    case notYet(String)
}

enum ClassRules {
    static let passMark = 10

    // MARK: Where you are

    /// `chapterCleared` has one entry per chapter of the Tableau, in order.
    static func standing(chapterCleared: [Bool], exams: [String: ExamResult]) -> ClassStanding {
        func passed(_ exam: ExamID) -> Bool { exams[exam.rawValue]?.isPassed ?? false }

        if passed(.entree) {
            var current = SchoolClass.sixieme
            while current != .troisieme, let exam = current.leavingExam, passed(exam), let up = current.next {
                current = up
            }
            if current == .troisieme, passed(.brevet) {
                return ClassStanding(current: nil, graduated: true, nextExam: nil)
            }
            return ClassStanding(current: current, graduated: false, nextExam: current.leavingExam)
        }

        // Primaire: one class per chapter cleared in a row, from the start.
        let leading = chapterCleared.prefix(4).prefix { $0 }.count
        let primaire: [SchoolClass] = [.cp, .ce1, .ce2, .cm1, .cm2]
        let current = primaire[min(leading, 4)]
        return ClassStanding(current: current, graduated: false, nextExam: current == .cm2 ? .entree : nil)
    }

    /// Whether an exam can be sat now, and if not, why (in words for the learner).
    static func eligibility(for exam: ExamID, chapterCleared: [Bool], exams: [String: ExamResult],
                            scenes: SceneData) -> ExamEligibility {
        if exam == .entree {
            guard chapterCleared.count >= 7, chapterCleared.prefix(7).allSatisfy({ $0 }) else {
                return .notYet("Clear every chapter on the Tableau first, up to 90 to 100.")
            }
            return .ready
        }
        guard let before = exam.previous, exams[before.rawValue]?.isPassed ?? false else {
            return .notYet("Pass the \(exam.previous?.title ?? "earlier exam") first.")
        }
        if case .rounds(let rounds) = exam.plan {
            for round in rounds where scenes.unlockedTier(for: round.kind) < SceneTier.count {
                return .notYet("Pass \(round.kind.title) at Normal first (\(SceneTier.passMark) out of 20).")
            }
        }
        return .ready
    }

    // MARK: Marking

    /// The ten numbers for the entrance exam: six from the hard end (70 to 100) and four from below.
    static func entranceNumbers<G: RandomNumberGenerator>(using rng: inout G) -> [Int] {
        let hard = Array((70...100).shuffled(using: &rng).prefix(6))
        let easy = Array((0...69).shuffled(using: &rng).prefix(4))
        return (hard + easy).shuffled(using: &rng)
    }

    /// The mark out of 20 for an exam of several scene rounds: their marks, averaged.
    static func grade(roundMarks: [Int]) -> Int {
        guard !roundMarks.isEmpty else { return 0 }
        return Int((Double(roundMarks.reduce(0, +)) / Double(roundMarks.count)).rounded())
    }

    /// The mark out of 20 for a one-try question exam.
    static func grade(correct: Int, total: Int) -> Int {
        guard total > 0 else { return 0 }
        return Int((20 * Double(min(max(correct, 0), total)) / Double(total)).rounded())
    }

    /// Saves a sitting. Nothing is ever lost: a failed sitting changes only the count, and the best
    /// grade only goes up.
    static func record(_ results: inout [String: ExamResult], exam: ExamID, grade: Int, day: String) -> ExamOutcome {
        var entry = results[exam.rawValue] ?? ExamResult()
        let wasPassed = entry.isPassed
        let mentionBefore = entry.mention?.rawValue ?? 0
        let bestBefore = entry.best
        let mark = min(max(grade, 0), 20)
        let passed = mark >= passMark

        entry.sittings += 1
        entry.best = max(entry.best, mark)
        if passed && entry.passedOn == nil { entry.passedOn = day }
        results[exam.rawValue] = entry

        return ExamOutcome(grade: mark, passed: passed, firstPass: passed && !wasPassed,
                           mention: Mention.forGrade(mark),
                           improvedMention: (entry.mention?.rawValue ?? 0) > mentionBefore,
                           newBest: mark > bestBefore)
    }

    /// The bac blanc: one round of each scene, all at Rapide.
    static let bacBlancRounds: [ExamID.SceneRoundPlan] = [
        ExamID.SceneRoundPlan(kind: .phone, tier: 3), ExamID.SceneRoundPlan(kind: .price, tier: 3),
        ExamID.SceneRoundPlan(kind: .time, tier: 3), ExamID.SceneRoundPlan(kind: .date, tier: 3)
    ]

    /// Saves a bac blanc. Only the best score is kept.
    static func recordBacBlanc(_ record: inout BacBlanc, grade: Int) -> ExamOutcome {
        let mark = min(max(grade, 0), 20)
        let bestBefore = record.best
        let mentionBefore = Mention.forGrade(bestBefore)?.rawValue ?? 0
        record.sittings += 1
        record.best = max(record.best, mark)
        return ExamOutcome(grade: mark, passed: mark >= passMark, firstPass: false,
                           mention: Mention.forGrade(mark),
                           improvedMention: (Mention.forGrade(record.best)?.rawValue ?? 0) > mentionBefore,
                           newBest: mark > bestBefore)
    }

    /// Gommettes a sitting earns: a Très bien, and the brevet the first time it is passed.
    static func gommettes(earnedBy outcome: ExamOutcome, exam: ExamID) -> [String] {
        var ids: [String] = []
        if outcome.mention == .tresBien { ids.append("tresbien") }
        if exam == .brevet && outcome.firstPass { ids.append("brevet") }
        return ids
    }

    /// The numbers for the revision page after a failed exam: the ones missed, once each.
    static func revisionNumbers(missed: [Int], limit: Int = 8) -> [Int] {
        var seen = Set<Int>()
        return Array(missed.filter { seen.insert($0).inserted }.prefix(limit))
    }

    /// One-off credit for a learner who had cleared every chapter before classes existed:
    /// the entrance exam is passed. Returns true if credit was given.
    @discardableResult
    static func creditExistingLearner(chapterCleared: [Bool], exams: inout [String: ExamResult]) -> Bool {
        guard exams.isEmpty, chapterCleared.count >= 7, chapterCleared.prefix(7).allSatisfy({ $0 }) else { return false }
        exams[ExamID.entree.rawValue] = ExamResult(best: 0, sittings: 0, passedOn: nil, credit: true)
        return true
    }
}
