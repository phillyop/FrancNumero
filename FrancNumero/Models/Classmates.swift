import Foundation

/// The virtual class: nine invented classmates whose weekly report cards are worked out with the
/// same rules as the learner's. Everything is pure and seeded, so the same class comes back after a
/// restore. Nothing here is a real person, and the screens say so.

/// A small seeded generator. (Swift's own hashing changes on every launch, so it can't be used.)
struct ClassRandom: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// The same number for the same text on every launch.
    static func stableHash(_ text: String) -> UInt64 {
        var hash: UInt64 = 0xCBF2_9CE4_8422_2325
        for byte in text.utf8 { hash = (hash ^ UInt64(byte)) &* 0x100_0000_01B3 }
        return hash
    }
}

/// A classmate's temperament: how often they write, finish the quest, and get test answers right.
struct Temperament: Equatable {
    let slot: Int
    let note: String
    let presence: Double
    let homework: Double
    let test: Double
    let skipsTest: Double
    /// Added to every chance for each week spent in the class, up to twelve.
    let drift: Double
}

/// One classmate's week, as saved.
struct ClassMember: Codable, Equatable {
    var slot: Int
    var name: String
    var pages: Int
    var quests: Int
    var test: Int?
    var grade: Int
}

/// The whole class for one finished week, kept so results never change afterwards.
struct ClassWeekResult: Codable, Equatable, Identifiable {
    var week: String
    /// The class it was for, such as "6e".
    var key: String
    var members: [ClassMember]
    var id: String { week }
}

struct ClassRow: Identifiable, Equatable {
    let id: String
    let name: String
    let grade: Int
    let pages: Int
    let days: Int
    let quests: Int
    let test: Int?
    let isYou: Bool
    let note: String?
}

enum ChaseTarget: Equatable {
    case classmate(name: String, grade: Int)
    case yourBest(grade: Int)

    var grade: Int {
        switch self {
        case .classmate(_, let grade), .yourBest(let grade): return grade
        }
    }
}

enum ChaseNeed: Equatable {
    /// Needs this many right out of ten on Friday's test.
    case need(testOutOfTen: Int)
    case onTrack
    case outOfReach
}

enum ClassmateRules {
    static let size = 9

    static let temperaments: [Temperament] = [
        Temperament(slot: 0, note: "Steady every week.", presence: 0.93, homework: 0.85, test: 0.80, skipsTest: 0.03, drift: 0),
        Temperament(slot: 1, note: "Top of the class, nearly always.", presence: 0.97, homework: 0.93, test: 0.90, skipsTest: 0.02, drift: 0),
        Temperament(slot: 2, note: "Reliable, with a good week now and then.", presence: 0.88, homework: 0.70, test: 0.70, skipsTest: 0.05, drift: 0),
        Temperament(slot: 3, note: "A sprinter: brilliant at the test, patchy on the other days.", presence: 0.70, homework: 0.45, test: 0.92, skipsTest: 0.05, drift: 0),
        Temperament(slot: 4, note: "Getting better every week.", presence: 0.85, homework: 0.65, test: 0.68, skipsTest: 0.05, drift: 0.008),
        Temperament(slot: 5, note: "Up and down, and sometimes skips the test.", presence: 0.75, homework: 0.55, test: 0.65, skipsTest: 0.15, drift: 0),
        Temperament(slot: 6, note: "Always does the work, finds the test harder.", presence: 0.95, homework: 0.90, test: 0.55, skipsTest: 0.05, drift: 0),
        Temperament(slot: 7, note: "Often away, but comes back.", presence: 0.55, homework: 0.40, test: 0.60, skipsTest: 0.25, drift: 0),
        Temperament(slot: 8, note: "Slow but sure.", presence: 0.80, homework: 0.60, test: 0.60, skipsTest: 0.05, drift: 0)
    ]

    static let namePool = [
        "Camille", "Amina", "Lucas", "Mehdi", "Inès", "Noah", "Léa", "Yanis", "Chloé", "Hugo", "Jade", "Sacha",
        "Manon", "Théo", "Zoé", "Nathan", "Sarah", "Louis", "Emma", "Ilyès", "Louise", "Adam", "Clara", "Malik",
        "Eva", "Jules", "Anaïs", "Karim", "Alice", "Enzo", "Maëlle", "Tom", "Nora", "Paul", "Lina", "Rayan"
    ]

    /// The nine names for a class. Another class gets other classmates.
    static func names(seed: Int, key: String) -> [String] {
        var rng = ClassRandom(seed: UInt64(truncatingIfNeeded: seed) &* 31 &+ ClassRandom.stableHash(key))
        return Array(namePool.shuffled(using: &rng).prefix(size))
    }

    /// How far the class drifts towards the learner's level: a little, never fully.
    static func adaptation(recentGrades: [Int]) -> Double {
        let recent = recentGrades.suffix(6)
        guard !recent.isEmpty else { return 0 }
        let average = Double(recent.reduce(0, +)) / Double(recent.count)
        return min(0.08, max(-0.06, 0.25 * (average / 20 - 0.65)))
    }

    static func member(_ temperament: Temperament, name: String, week: String, seed: Int,
                       shift: Double, weeksIn: Int) -> ClassMember {
        var rng = ClassRandom(seed: ClassRandom.stableHash("\(seed)|\(temperament.slot)|\(week)"))
        func chance(_ base: Double) -> Double {
            min(0.97, max(0.05, base + shift + temperament.drift * Double(min(weeksIn, 12))))
        }
        var pages = 0
        var quests = 0
        for _ in 0..<7 {
            if Double.random(in: 0..<1, using: &rng) < chance(temperament.presence) {
                pages += 1
                if Double.random(in: 0..<1, using: &rng) < chance(temperament.homework) { quests += 1 }
            }
        }
        var test: Int?
        if Double.random(in: 0..<1, using: &rng) >= temperament.skipsTest {
            test = (0..<BulletinRules.testQuestions).filter { _ in Double.random(in: 0..<1, using: &rng) < chance(temperament.test) }.count
        }
        let grade = BulletinRules.grade(attendance: Double(pages) / 7, homework: Double(quests) / 7,
                                        test: test.map { Double($0) / Double(BulletinRules.testQuestions) })
        return ClassMember(slot: temperament.slot, name: name, pages: pages, quests: quests, test: test, grade: grade)
    }

    /// The class's week. `recentGrades` are the learner's report cards from before this week.
    static func makeResult(week: String, key: String, seed: Int, weeksIn: Int, recentGrades: [Int]) -> ClassWeekResult {
        let shift = adaptation(recentGrades: recentGrades)
        let cast = names(seed: seed, key: key)
        let members = temperaments.map {
            member($0, name: cast[$0.slot], week: week, seed: seed, shift: shift, weeksIn: weeksIn)
        }
        return ClassWeekResult(week: week, key: key, members: members)
    }

    // MARK: Ranking

    /// 1 plus the classmates with a higher grade. Equal grades share a place.
    static func rank(of you: Bulletin, in result: ClassWeekResult) -> Int {
        1 + result.members.filter { $0.grade > you.grade }.count
    }

    /// The whole class, best first. Among equal grades you come first.
    static func table(you: Bulletin, result: ClassWeekResult) -> [ClassRow] {
        var rows = result.members.map { member in
            ClassRow(id: "m\(member.slot)", name: member.name, grade: member.grade, pages: member.pages, days: 7,
                     quests: member.quests, test: member.test, isYou: false,
                     note: temperaments.first { $0.slot == member.slot }?.note)
        }
        rows.append(ClassRow(id: "you", name: "You", grade: you.grade, pages: you.pages, days: you.days,
                             quests: you.quests, test: you.test, isYou: true, note: nil))
        return rows.enumerated().sorted { a, b in
            if a.element.grade != b.element.grade { return a.element.grade > b.element.grade }
            if a.element.isYou != b.element.isYou { return a.element.isYou }
            return a.offset < b.offset
        }.map { $0.element }
    }

    static func average(of you: Bulletin, in result: ClassWeekResult) -> Double {
        let grades = result.members.map { $0.grade } + [you.grade]
        return Double(grades.reduce(0, +)) / Double(grades.count)
    }

    static func teacherRemark(average: Double) -> (french: String, english: String) {
        switch average {
        case 16...: return ("Une classe remarquable !", "A remarkable class this week.")
        case 14...: return ("La classe travaille bien.", "The class is working well.")
        case 12...: return ("Du bon travail, peut mieux faire.", "Good work, and room to do better.")
        default: return ("Un peu plus de travail, tout le monde.", "A little more work from everyone.")
        }
    }

    // MARK: Chasing a mark

    /// Who to chase: the classmate just above your last report card, or, at the top of the class,
    /// your own best week.
    static func target(yourLast: Int, members: [ClassMember], yourBest: Int) -> ChaseTarget? {
        if let above = members.filter({ $0.grade > yourLast }).min(by: { $0.grade < $1.grade }) {
            return .classmate(name: above.name, grade: above.grade)
        }
        return yourBest > yourLast ? .yourBest(grade: yourBest) : nil
    }

    /// What you need on Friday's test to reach `target` this week, supposing you write every page
    /// and finish every quest from today on.
    static func need(target: Int, week: String, today: String, completed: Set<String>, excused: Set<String>,
                     questsDone: Set<String>, firstDay: String?, testTaken: Int?,
                     calendar: Calendar = .current) -> ChaseNeed {
        let counted = BulletinRules.days(of: week, calendar: calendar).filter { day in
            !excused.contains(day) && (firstDay.map { day >= $0 } ?? true)
        }
        guard !counted.isEmpty else { return .onTrack }
        let pages = counted.filter { $0 >= today || completed.contains($0) }.count
        let quests = counted.filter { $0 >= today || questsDone.contains($0) }.count
        let attendance = Double(pages) / Double(counted.count)
        let homework = Double(quests) / Double(counted.count)
        let questions = Double(BulletinRules.testQuestions)

        if let taken = testTaken {
            let grade = BulletinRules.grade(attendance: attendance, homework: homework, test: Double(taken) / questions)
            return grade >= target ? .onTrack : .outOfReach
        }
        for right in 0...BulletinRules.testQuestions {
            if BulletinRules.grade(attendance: attendance, homework: homework, test: Double(right) / questions) >= target {
                return right == 0 ? .onTrack : .need(testOutOfTen: right)
            }
        }
        return .outOfReach
    }
}
