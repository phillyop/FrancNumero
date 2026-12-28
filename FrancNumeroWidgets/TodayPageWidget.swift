import SwiftUI
import WidgetKit

// MARK: - Timeline

struct TodayEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

/// The widget's story changes through the day, not just when the app runs: at midnight a new page is
/// due, at 18:00 a run in danger gets a nudge, at 21:00 a last call. Those moments are scheduled as
/// timeline entries, so the widget is right even if the app hasn't been opened.
struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry {
        TodayEntry(date: Date(), snapshot: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        let snapshot = context.isPreview ? WidgetSnapshot.sample : (WidgetSnapshot.load() ?? WidgetSnapshot())
        completion(TodayEntry(date: Date(), snapshot: snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        let snapshot = WidgetSnapshot.load() ?? WidgetSnapshot()
        let calendar = Calendar.current
        let now = Date()

        var dates: [Date] = [now]
        for dayOffset in 0...2 {
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: calendar.startOfDay(for: now)) else { continue }
            for hour in [0, 18, 21] {
                if let moment = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day), moment > now {
                    dates.append(moment)
                }
            }
        }
        let entries = dates.sorted().map { TodayEntry(date: $0, snapshot: snapshot) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

// MARK: - What the widget has to say

struct TodayState {
    let date: Date
    let run: Int
    let status: WidgetSnapshot.RunState
    let done: Bool
    /// A day off covers today, so there is nothing to do.
    let dayOff: Bool
    let week: [WidgetSnapshot.WeekDay]
    let hour: Int
    let hasData: Bool
    let newCount: Int
    let dueCount: Int
    /// Streak freezes left this month.
    let excuses: Int
    let quest: WidgetSnapshot.DayQuest?

    /// The medium widget's small print: the devoir, unless a warning about the run matters more.
    var footnote: String {
        guard let quest, hasData, status != .protected, !atRisk else { return detail }
        return quest.done ? "Devoir du jour : fait ✓" : "Devoir : \(quest.text)"
    }

    init(entry: TodayEntry) {
        let s = entry.snapshot
        let calendar = Calendar.current
        let key = WidgetSnapshot.dayKey(entry.date, calendar: calendar)

        date = entry.date
        quest = s.quest(on: key)
        run = s.runLength(on: key)
        status = s.runState(on: key)
        done = s.pageDone(on: key)
        dayOff = s.excusedDays.contains(key) && !s.pageDone(on: key)
        week = s.week(endingOn: key, calendar: calendar)
        hour = calendar.component(.hour, from: entry.date)
        hasData = s.hasOnboarded
        newCount = s.newCount
        dueCount = s.dueCount
        excuses = s.excuses
    }

    /// A run is on the line this evening.
    var atRisk: Bool { !done && !dayOff && run > 0 && hour >= 18 }
    var urgent: Bool { !done && !dayOff && run > 0 && hour >= 21 }

    var weekday: String {
        date.formatted(.dateTime.weekday(.wide).locale(Locale(identifier: "fr_FR")))
    }

    var weekdayShort: String {
        date.formatted(.dateTime.weekday(.abbreviated).locale(Locale(identifier: "fr_FR")))
    }

    var dayMonth: String {
        date.formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "fr_FR")))
    }

    /// The big line.
    var headline: String {
        if !hasData { return "Open your cahier" }
        if done { return "Page done" }
        if dayOff { return "Day off" }
        if urgent { return "Last call !" }
        switch status {
        case .fresh: return "Your first page"
        case .broken: return "Start a new run"
        default: return "Today’s page"
        }
    }

    /// The line under it.
    var detail: String {
        if !hasData { return "Open FrancNumero once to begin." }
        if done { return "Back tomorrow." }
        if dayOff { return "Your run is safe. Back tomorrow." }
        if urgent { return "Your \(run)-day run ends tonight." }
        if atRisk { return "Your \(run)-day run needs today’s page." }
        switch status {
        case .fresh: return "Three minutes. Tap to start."
        case .broken: return "One page restarts it."
        case .protected: return "Open the app: a freeze can save your run."
        default:
            var pieces: [String] = []
            if newCount > 0 { pieces.append("\(newCount) new") }
            if dueCount > 0 { pieces.append("\(dueCount) to review") }
            return pieces.isEmpty ? "Tap to write it." : pieces.joined(separator: ", ")
        }
    }

    /// The headline is the teacher's red pen when something needs doing tonight.
    var headlineIsUrgent: Bool { urgent }

    var link: URL {
        (!hasData || done || status == .protected) ? WidgetLink.today : WidgetLink.lesson
    }

    /// Short text for the Lock Screen's inline slot.
    var inlineText: String {
        if !hasData { return "Open FrancNumero" }
        if done { return run > 0 ? "\(run) days · page done" : "Page done" }
        if dayOff { return "\(run) days · day off" }
        if urgent { return "Run of \(run) ends tonight" }
        if run == 0 { return "Write your first page" }
        return "\(run) days · page due"
    }
}

// MARK: - Home Screen: shared pieces

/// "Page done" with a tick, or what needs doing, in the teacher's handwriting. Red pen for a last call.
struct TodayStatusLine: View {
    let state: TodayState
    var size: CGFloat = 21

    var body: some View {
        HStack(spacing: 5) {
            if state.done {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: size * 0.75))
                    .foregroundStyle(WSticker.green)
                    .widgetAccentable()
            }
            Text(state.headline)
                .font(WFont.hand(size))
                .foregroundStyle(state.headlineIsUrgent ? WPalette.pen : WPalette.ink)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
        }
    }
}

/// Streak freezes left this month, as the little envelope used on the week's circles.
struct FreezeCount: View {
    let count: Int

    var body: some View {
        HStack(spacing: 2) {
            Image(systemName: "envelope.fill")
            Text("\(count)")
        }
        .font(WFont.ui(10, weight: .semibold))
        .foregroundStyle(WPalette.inkMuted)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(count == 1 ? "1 streak freeze left this month" : "\(count) streak freezes left this month")
    }
}

// MARK: - Home Screen: small

/// A page of a school book: the date on washi tape, the run on a folded corner, this week's gommettes.
struct TodaySmallView: View {
    let state: TodayState

    private let fold: CGFloat = 100

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack(alignment: .topLeading) {
                Sparkle()
                    .fill(WSticker.red)
                    .frame(width: 11, height: 11)
                    .position(x: 20, y: 58)
                Sparkle()
                    .fill(WSticker.blue)
                    .frame(width: 8, height: 8)
                    .position(x: 38, y: 76)

                VStack(alignment: .leading, spacing: 4) {
                    TodayStatusLine(state: state, size: 17)
                    WeekStickers(days: state.week, size: 13, showsLetters: false)
                }
                .padding(.leading, 12)
                .padding(.bottom, 12)
                .frame(width: w, height: h, alignment: .bottomLeading)

                WashiTape(text: "\(state.weekdayShort) \(state.dayMonth)", width: 64, height: 19, fontSize: 9.5)
                    .rotationEffect(.degrees(-3))
                    .position(x: 28, y: 20)

                DogEarCount(count: state.run, active: state.run > 0,
                            label: state.run == 1 ? "jour" : "jours", size: fold)
                    .position(x: w - fold / 2, y: fold / 2)
            }
            .frame(width: w, height: h)
        }
    }
}

// MARK: - Home Screen: medium

struct TodayMediumView: View {
    let state: TodayState

    private let fold: CGFloat = 132

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack(alignment: .topLeading) {
                Sparkle()
                    .fill(WSticker.red)
                    .frame(width: 10, height: 10)
                    .position(x: w - fold - 12, y: 18)
                Sparkle()
                    .fill(WSticker.blue)
                    .frame(width: 12, height: 12)
                    .position(x: w - 20, y: h - 14)

                VStack(alignment: .leading, spacing: 3) {
                    TodayStatusLine(state: state, size: 22)
                    HStack(alignment: .center, spacing: 6) {
                        Squiggle()
                            .stroke(WPalette.pen, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                            .frame(width: 84, height: 5)
                        Spacer(minLength: 0)
                        if state.run > 0 && state.excuses > 0 {
                            FreezeCount(count: state.excuses)
                        }
                    }
                    Text(state.footnote)
                        .font(WFont.ui(10.5))
                        .foregroundStyle(WPalette.inkMuted)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    WeekStickers(days: state.week, size: 19, showsLetters: true)
                }
                .padding(.leading, 18)
                .padding(.top, 42)
                .padding(.bottom, 12)
                .frame(width: w - fold - 2, height: h, alignment: .topLeading)

                WashiTape(text: "\(state.weekday) \(state.dayMonth)")
                    .rotationEffect(.degrees(-3))
                    .position(x: 58, y: 24)

                DogEarCount(count: state.run, active: state.run > 0,
                            label: state.run == 1 ? "jour de suite" : "jours de suite", size: fold)
                    .position(x: w - fold / 2, y: fold / 2)
            }
            .frame(width: w, height: h)
        }
    }
}

// MARK: - Lock Screen

struct TodayCircularView: View {
    let state: TodayState

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            WeekRing(days: state.week)
                .padding(4)
            VStack(spacing: 0) {
                Image(systemName: state.done || state.dayOff ? "checkmark" : "bookmark.fill")
                    .font(.system(size: 9, weight: .bold))
                Text("\(state.run)")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .minimumScaleFactor(0.6)
            }
        }
        .widgetAccentable()
    }
}

struct TodayRectangularView: View {
    let state: TodayState

    private var title: String {
        state.run == 0 ? "FrancNumero" : "\(state.run)-day run"
    }

    private var line: String {
        if !state.hasData { return "Open the app to begin" }
        if state.done {
            if let quest = state.quest, !quest.done { return "Devoir : \(quest.text)" }
            return "Page done"
        }
        if state.urgent { return "Ends tonight. Write today’s page" }
        if state.atRisk { return "Today’s page keeps it going" }
        return "Today’s page is waiting"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: "bookmark.fill")
                    .font(.system(size: 11))
                Text(title)
                    .font(.headline)
                    .widgetAccentable()
            }
            Text(line)
                .font(.caption)
                .minimumScaleFactor(0.8)
                .lineLimit(1)
            AccessoryDots(days: state.week)
                .padding(.top, 1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct TodayInlineView: View {
    let state: TodayState

    var body: some View {
        Label(state.inlineText, systemImage: "bookmark.fill")
    }
}

// MARK: - Entry view and widget

struct TodayEntryView: View {
    let entry: TodayEntry

    @Environment(\.widgetFamily) private var family

    var body: some View {
        let state = TodayState(entry: entry)
        switch family {
        case .systemMedium:
            TodayMediumView(state: state)
                .widgetURL(state.link)
                .paperWidgetBackground()
        case .accessoryCircular:
            TodayCircularView(state: state)
                .widgetURL(state.link)
                .clearWidgetBackground()
        case .accessoryRectangular:
            TodayRectangularView(state: state)
                .widgetURL(state.link)
                .clearWidgetBackground()
        case .accessoryInline:
            TodayInlineView(state: state)
                .widgetURL(state.link)
                .clearWidgetBackground()
        default:
            TodaySmallView(state: state)
                .widgetURL(state.link)
                .paperWidgetBackground()
        }
    }
}

struct TodayPageWidget: Widget {
    static let kind = "FrancNumeroToday"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: TodayProvider()) { entry in
            TodayEntryView(entry: entry)
        }
        .configurationDisplayName("Today’s page")
        .description("Your run, your week, and whether today’s page is written. It gets louder in the evening if your run is at risk.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
        // The Home Screen versions draw right to the edge (the folded corner sits in the very corner of the page).
        .contentMarginsDisabled()
    }
}

// MARK: - Previews

#Preview("Small", as: .systemSmall) {
    TodayPageWidget()
} timeline: {
    TodayEntry(date: Date(), snapshot: .sample)
    TodayEntry(date: Date(), snapshot: .sampleDone)
    TodayEntry(date: Date(), snapshot: .sampleLongRun)
    TodayEntry(date: Date(), snapshot: .sampleFresh)
}

#Preview("Medium", as: .systemMedium) {
    TodayPageWidget()
} timeline: {
    TodayEntry(date: Date(), snapshot: .sample)
    TodayEntry(date: Date(), snapshot: .sampleDone)
    TodayEntry(date: Date(), snapshot: .sampleLongRun)
    TodayEntry(date: Date(), snapshot: .sampleFresh)
}

#Preview("Circular", as: .accessoryCircular) {
    TodayPageWidget()
} timeline: {
    TodayEntry(date: Date(), snapshot: .sample)
    TodayEntry(date: Date(), snapshot: .sampleDone)
}

#Preview("Rectangular", as: .accessoryRectangular) {
    TodayPageWidget()
} timeline: {
    TodayEntry(date: Date(), snapshot: .sample)
    TodayEntry(date: Date(), snapshot: .sampleDone)
}

#Preview("Inline", as: .accessoryInline) {
    TodayPageWidget()
} timeline: {
    TodayEntry(date: Date(), snapshot: .sample)
}
