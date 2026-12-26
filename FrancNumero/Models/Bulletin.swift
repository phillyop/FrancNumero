import Foundation

/// A week's report card: a mark out of 20 from attendance, homework (the daily quests) and the
/// Friday test. Weeks run Monday to Sunday.
struct Bulletin: Codable, Equatable, Identifiable {
    /// The Monday the week starts on, as a day key.
    var week: String
    /// Days the learner wrote a page, and the days that could have counted (frozen days and days
    /// before the learner started are left out).
    var pages: Int
    var days: Int
    /// Daily quests finished, out of the same days.
    var quests: Int
    /// Friday test answers right out of ten. Nil if the test was skipped.
    var test: Int?
    var grade: Int

    var id: String { week }

    /// e.g. "5 of 7 days, 4 quests, test 9/10".
    var summaryLine: String {
        let daysPart = days == 0 ? "freeze days only" : "\(pages) of \(days) \(days == 1 ? "day" : "days")"
        let questPart = "\(quests) \(quests == 1 ? "quest" : "quests")"
        let testPart = test.map { "test \($0)/\(BulletinRules.testQuestions)" } ?? "test missed"
        return [daysPart, questPart, testPart].joined(separator: ", ")
    }

    var remark: (french: String, english: String) { BulletinRules.remark(grade: grade, testSkipped: test == nil) }
}

/// Where the Friday test stands this week.
enum WeeklyTestStatus: Equatable {
    case notYet                                   // Monday to Thursday
    case available(week: String)                  // Friday to Sunday, not taken yet
    case done(week: String, correct: Int)
}

enum BulletinRules {
    static let attendanceWeight = 0.3
    static let homeworkWeight = 0.3
    static let testWeight = 0.4
    static let testQuestions = 10
    /// Older report cards are dropped from the saved profile.
    static let weeksKept = 12

    /// The Monday of the week `day` falls in.
    static func weekStart(of day: String, calendar: Calendar = .current) -> String {
        guard let date = DayKey.date(from: day, calendar: calendar) else { return day }
        let weekday = calendar.component(.weekday, from: date)   // 1 = Sunday ... 7 = Saturday
        return DayKey.adding(-((weekday + 5) % 7), to: day, calendar: calendar)
    }

    static func days(of week: String, calendar: Calendar = .current) -> [String] {
        (0..<7).map { DayKey.adding($0, to: week, calendar: calendar) }
    }

    /// Works out one finished week. `firstDay` is the learner's first page, so a learner who
    /// starts on Wednesday is not marked absent on Monday and Tuesday.
    static func make(week: String, completed: Set<String>, excused: Set<String>, quests: [QuestRecord],
                     testCorrect: Int?, firstDay: String?, calendar: Calendar = .current) -> Bulletin {
        let counted = days(of: week, calendar: calendar).filter { day in
            !excused.contains(day) && (firstDay.map { day >= $0 } ?? true)
        }
        let pages = counted.filter { completed.contains($0) }.count
        let done = counted.filter { day in quests.contains { $0.day == day && $0.isDone } }.count
        // A week with nothing to ask for (all frozen) gives full marks for those two parts.
        let attendance = counted.isEmpty ? 1 : Double(pages) / Double(counted.count)
        let homework = counted.isEmpty ? 1 : Double(done) / Double(counted.count)
        let test = testCorrect.map { Double(min(max($0, 0), testQuestions)) / Double(testQuestions) }
        return Bulletin(week: week, pages: pages, days: counted.count, quests: done, test: testCorrect,
                        grade: grade(attendance: attendance, homework: homework, test: test))
    }

    /// The mark out of 20 from the three parts, each a fraction from 0 to 1. A missed test is `nil`.
    static func grade(attendance: Double, homework: Double, test: Double?) -> Int {
        let score = attendanceWeight * attendance + homeworkWeight * homework + testWeight * (test ?? 0)
        return Int((20 * score).rounded())
    }

    /// Finished weeks that still need a report card, oldest first: from the learner's first week
    /// up to last week, at most the last `weeksKept`.
    /// `notBefore` is the first week that is graded at all: weeks from before the report card
    /// existed had no Friday test or quests, so grading them would only mark the learner down.
    static func weeksToClose(today: String, existing: [Bulletin], firstDay: String?, notBefore: String? = nil,
                             calendar: Calendar = .current) -> [String] {
        guard let firstDay else { return [] }
        let current = weekStart(of: today, calendar: calendar)
        var first = weekStart(of: firstDay, calendar: calendar)
        if let notBefore, notBefore > first { first = notBefore }
        var weeks: [String] = []
        var week = DayKey.adding(-7, to: current, calendar: calendar)
        while week >= first && weeks.count < weeksKept {
            if !existing.contains(where: { $0.week == week }) { weeks.insert(week, at: 0) }
            week = DayKey.adding(-7, to: week, calendar: calendar)
        }
        return weeks
    }

    /// One-off clean-up for report cards written before grading began: earlier weeks that were
    /// marked with a missed test, because the test didn't exist yet, are removed.
    static func withoutUnfairBackfill(_ bulletins: [Bulletin], gradingStarts: String) -> [Bulletin] {
        bulletins.filter { !($0.week < gradingStarts && $0.test == nil) }
    }

    /// The test opens on Friday and stays open until Sunday night, so one busy Friday costs nothing.
    static func testStatus(today: String, tests: [String: Int], calendar: Calendar = .current) -> WeeklyTestStatus {
        let week = weekStart(of: today, calendar: calendar)
        if let correct = tests[week] { return .done(week: week, correct: correct) }
        return DayKey.daysBetween(week, today, calendar: calendar) >= 4 ? .available(week: week) : .notYet
    }

    /// The numbers for the Friday test: the ones met this week first, then others already known,
    /// then (for a beginner) any unlocked number, so there are always ten.
    static func testNumbers<G: RandomNumberGenerator>(unlocked: [Int], records: [MasteryRecord], today: String,
                                                      calendar: Calendar = .current, using rng: inout G) -> [Int] {
        let week = weekStart(of: today, calendar: calendar)
        let known = unlocked.filter { records.indices.contains($0) && records[$0].seen > 0 }
        let thisWeek = known.filter { (records[$0].lastSeen ?? "") >= week }.shuffled(using: &rng)
        let others = known.filter { !thisWeek.contains($0) }.shuffled(using: &rng)
        var picked = Array((thisWeek + others).prefix(testQuestions))
        if picked.count < testQuestions {
            let rest = unlocked.filter { !picked.contains($0) }.shuffled(using: &rng)
            picked += rest.prefix(testQuestions - picked.count)
        }
        return picked
    }

    static func remark(grade: Int, testSkipped: Bool) -> (french: String, english: String) {
        if testSkipped { return ("Il manque le contrôle.", "Friday’s test was missed. Give it a go next week.") }
        return Remark.forGrade(grade)
    }
}
