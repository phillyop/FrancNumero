import Foundation

enum ReminderRules {
    /// No more reminders for the rest of today: the page is written, or the learner took the day off.
    /// Tomorrow's reminder is never affected.
    static func quietToday(pageDone: Bool, dayOff: String?, today: String) -> Bool {
        pageDone || dayOff == today
    }
}
