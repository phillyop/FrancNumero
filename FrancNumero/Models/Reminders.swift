import Foundation

enum ReminderRules {
    /// No more reminders for the rest of today: the page is written, or the learner took the day off.
    /// Tomorrow's reminder is never affected.
    static func quietToday(pageDone: Bool, dayOff: String?, today: String) -> Bool {
        pageDone || dayOff == today
    }
}

/// What was saved when a day off also protected the run, so it can be taken back.
struct DayOffCover: Codable, Equatable {
    var day: String
    /// The run's last day before the day off, to restore if the day is given back.
    var previousLastDay: String?
}

/// A day off silences the rest of the day's reminders. When the run is alive and a streak freeze is
/// left, it also covers the day, so the run carries on tomorrow even if no page is written today.
/// Writing a page that same day, or changing your mind, takes the cover back and returns the freeze.
enum DayOffRules {
    static func canCover(status: StreakStatus, run: Int, freezesLeft: Int, pageDone: Bool) -> Bool {
        !pageDone && run > 0 && status == .waiting && freezesLeft > 0
    }

    static func apply(_ d: inout AppData, today: String, covers: Bool) {
        d.dayOff = today
        guard covers else { return }
        d.dayOffCover = DayOffCover(day: today, previousLastDay: d.streak.lastDay)
        if !d.excusedDays.contains(today) { d.excusedDays.append(today) }
        d.streak.lastDay = today
    }

    /// Takes back a day off's cover. A cover from an earlier day is only forgotten: that day has passed.
    static func release(_ d: inout AppData, today: String) {
        guard let cover = d.dayOffCover else { return }
        if cover.day == today {
            d.excusedDays.removeAll { $0 == today }
            d.streak.lastDay = cover.previousLastDay
        }
        d.dayOffCover = nil
    }
}
