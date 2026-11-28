import Foundation

// MARK: - Day keys

/// Days are stored as "yyyy-MM-dd" strings in the user's calendar.
/// They sort in date order and never drift with time zones.
enum DayKey {
    static func key(for date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04ld-%02ld-%02ld", c.year ?? 1970, c.month ?? 1, c.day ?? 1)
    }

    static func date(from key: String, calendar: Calendar = .current) -> Date? {
        let p = key.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))
    }

    /// Whole days from `a` to `b` (positive when `b` is later).
    static func daysBetween(_ a: String, _ b: String, calendar: Calendar = .current) -> Int {
        guard let da = date(from: a, calendar: calendar),
              let db = date(from: b, calendar: calendar) else { return 0 }
        return calendar.dateComponents([.day], from: da, to: db).day ?? 0
    }

    static func adding(_ days: Int, to day: String, calendar: Calendar = .current) -> String {
        guard let start = date(from: day, calendar: calendar),
              let moved = calendar.date(byAdding: .day, value: days, to: start) else { return day }
        return Self.key(for: moved, calendar: calendar)
    }
}

// MARK: - Streak

/// A run survives missed days if the learner uses streak freezes (the "mots d'excuse"):
/// three free ones every calendar month, each covering one missed day.
struct StreakState: Codable, Equatable {
    var current = 0
    var best = 0
    var lastDay: String?
    /// No longer used. Freezes were once earned every 7 days; they are now a monthly allowance
    /// (see `FreezeRules`). The field stays so saved data still decodes.
    var excuses = 0
}

enum StreakStatus: Equatable {
    case fresh            // nothing logged yet
    case doneToday
    case waiting          // alive, today's page not written yet
    case protected        // days were missed, but streak freezes can still cover them
    case broken           // run ended
}

/// The streak-freeze rules: three free per calendar month, one missed day each.
enum FreezeRules {
    static let monthlyAllowance = 3
    /// A longer absence than this ends the run, however many freezes are left.
    static let maxMissedDays = 3

    static func monthKey(_ day: String) -> String { String(day.prefix(7)) }

    static func left(inMonth month: String, excused: [String]) -> Int {
        let used = excused.filter { monthKey($0) == month }.count
        return max(0, monthlyAllowance - used)
    }

    /// The missed days a freeze would cover, or nil when the run can't be saved.
    /// Each day counts against the month it falls in.
    static func coverableDays(_ s: StreakState, today: String, excused: [String],
                              calendar: Calendar = .current) -> [String]? {
        guard s.current > 0, let last = s.lastDay else { return nil }
        let missed = DayKey.daysBetween(last, today, calendar: calendar) - 1
        guard missed >= 1, missed <= maxMissedDays else { return nil }

        let days = (1...missed).map { DayKey.adding($0, to: last, calendar: calendar) }
        var needed: [String: Int] = [:]
        for day in days where !excused.contains(day) {
            needed[monthKey(day), default: 0] += 1
        }
        for (month, count) in needed where count > left(inMonth: month, excused: excused) {
            return nil
        }
        return days
    }
}

struct StreakUpdate {
    var state: StreakState
    var increased = false
}

enum StreakEngine {
    static func status(_ s: StreakState, today: String, excused: [String] = [],
                       calendar: Calendar = .current) -> StreakStatus {
        guard let last = s.lastDay else { return .fresh }
        let gap = DayKey.daysBetween(last, today, calendar: calendar)
        if gap <= 0 { return .doneToday }
        if gap == 1 { return .waiting }
        if FreezeRules.coverableDays(s, today: today, excused: excused, calendar: calendar) != nil {
            return .protected
        }
        return .broken
    }

    /// The number to show on screen: zero once the run has ended.
    static func displayStreak(_ s: StreakState, today: String, excused: [String] = [],
                              calendar: Calendar = .current) -> Int {
        switch status(s, today: today, excused: excused, calendar: calendar) {
        case .fresh, .broken: return 0
        case .doneToday, .waiting, .protected: return s.current
        }
    }

    /// Call once when a page is completed on `today`. Freezes are applied before this (they move
    /// `lastDay` up to yesterday), so a gap of more than one day here means the run is over.
    static func complete(_ s: StreakState, today: String, calendar: Calendar = .current) -> StreakUpdate {
        var next = s
        var update = StreakUpdate(state: s)

        if let last = s.lastDay {
            let gap = DayKey.daysBetween(last, today, calendar: calendar)
            if gap <= 0 { return update }   // already counted today
            next.current = gap == 1 ? next.current + 1 : 1
        } else {
            next.current = 1
        }

        next.lastDay = today
        next.best = max(next.best, next.current)
        update.state = next
        update.increased = true
        return update
    }
}
