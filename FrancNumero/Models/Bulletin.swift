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

    var remark: (french: String, english: String) { BulletinRules.remark(grade: grade, testSkipped: test == nil) }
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
        let test = Double(min(max(testCorrect ?? 0, 0), testQuestions)) / Double(testQuestions)
        let score = attendanceWeight * attendance + homeworkWeight * homework + testWeight * test
        return Bulletin(week: week, pages: pages, days: counted.count, quests: done,
                        test: testCorrect, grade: Int((20 * score).rounded()))
    }

    /// Finished weeks that still need a report card, oldest first: from the learner's first week
    /// up to last week, at most the last `weeksKept`.
    static func weeksToClose(today: String, existing: [Bulletin], firstDay: String?,
                             calendar: Calendar = .current) -> [String] {
        guard let firstDay else { return [] }
        let current = weekStart(of: today, calendar: calendar)
        let first = weekStart(of: firstDay, calendar: calendar)
        var weeks: [String] = []
        var week = DayKey.adding(-7, to: current, calendar: calendar)
        while week >= first && weeks.count < weeksKept {
            if !existing.contains(where: { $0.week == week }) { weeks.insert(week, at: 0) }
            week = DayKey.adding(-7, to: week, calendar: calendar)
        }
        return weeks
    }

    static func remark(grade: Int, testSkipped: Bool) -> (french: String, english: String) {
        if testSkipped { return ("Il manque le contrôle.", "Friday’s test was missed. Give it a go next week.") }
        return Remark.forGrade(grade)
    }
}
