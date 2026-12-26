import SwiftUI

struct CahierView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var scenes: SceneStore
    @State private var examRequest: ExamRequest?
    @State private var showClass = false
    @State private var showSettings = false

    var body: some View {
        ZStack {
            PaperBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 34) {
                    titleRow
                    classBlock
                    streakBlock
                    homeworkBlock
                    bulletinBlock
                    classmatesBlock
                    marksBlock
                    gommettesBlock
                    nextBlock
                }
                .padding(.leading, Metrics.pagePadding)
                .padding(.trailing, 24)
                .padding(.top, 16)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .environmentObject(store)
                .environmentObject(scenes)
        }
    }

    // MARK: Title

    private var titleRow: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Mon cahier")
                .font(Typeface.numeral(40, relativeTo: .largeTitle))
                .foregroundStyle(Palette.ink)
            Spacer()
            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.title3)
                    .foregroundStyle(Palette.ink)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Settings")
        }
    }

    // MARK: Level

    // MARK: Class

    private var classBlock: some View {
        let standing = store.classStanding
        let cleared = store.chapterCleared
        let passedCount = [ExamID.sixieme, .cinquieme, .quatrieme, .brevet]
            .filter { store.data.exams[$0.rawValue]?.isPassed ?? false }.count
        let progress: Double = standing.graduated ? 1
            : (standing.current?.stage == .college ? Double(passedCount) / 4
               : Double(cleared.filter { $0 }.count) / Double(max(1, cleared.count)))
        return VStack(alignment: .leading, spacing: 12) {
            if let current = standing.current {
                HStack(alignment: .firstTextBaseline, spacing: 14) {
                    Text(current.rawValue)
                        .font(Typeface.numeral(72, relativeTo: .largeTitle))
                        .foregroundStyle(Palette.ink)
                    Text(current.fullName)
                        .font(Typeface.serif(.title3).italic())
                        .foregroundStyle(Palette.inkMuted)
                        .minimumScaleFactor(0.7)
                        .lineLimit(2)
                }
            } else {
                Text("Brevet")
                    .font(Typeface.numeral(56, relativeTo: .largeTitle))
                    .foregroundStyle(Palette.ink)
            }
            InkProgressBar(value: progress, tint: Palette.pen)
            Text(classCaption(standing, cleared: cleared.filter { $0 }.count, total: cleared.count, passed: passedCount))
                .font(Typeface.ui(.footnote))
                .foregroundStyle(Palette.inkMuted)
            if let exam = standing.nextExam { examRow(exam) }
            ForEach(ExamID.allCases.filter { store.data.exams[$0.rawValue]?.isPassed ?? false }, id: \.self) { exam in
                passedRow(exam)
            }
            if standing.graduated { bacBlancRow }
        }
        .fullScreenCover(item: $examRequest) { request in
            ExamFlowView(request: request)
                .environmentObject(store)
                .environmentObject(scenes)
        }
    }

    private func classCaption(_ standing: ClassStanding, cleared: Int, total: Int, passed: Int) -> String {
        let points = "\(store.data.points.formatted()) bons points."
        if standing.graduated { return "Brevet passed. \(points)" }
        if standing.current?.stage == .college { return "\(passed) of 4 exams passed. \(points)" }
        return "\(cleared) of \(total) chapters cleared on the Tableau. \(points)"
    }

    @ViewBuilder
    private func examRow(_ exam: ExamID) -> some View {
        let eligibility = store.examEligibility(exam, scenes: scenes.data)
        VStack(alignment: .leading, spacing: 6) {
            Text("Next: \(exam.title)")
                .font(Typeface.serif(.body, weight: .semibold))
                .foregroundStyle(Palette.ink)
            switch eligibility {
            case .ready:
                Button { startExam(exam) } label: { Text("Passer l’examen") }
                    .buttonStyle(InkButtonStyle(kind: .primary))
            case .notYet(let reason):
                Text(reason)
                    .font(Typeface.ui(.footnote))
                    .foregroundStyle(Palette.inkMuted)
            }
        }
        .padding(.top, 4)
    }

    private func passedRow(_ exam: ExamID) -> some View {
        let result = store.data.exams[exam.rawValue]
        let ready = store.examEligibility(exam, scenes: scenes.data) == .ready
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(exam.title.prefix(1).uppercased() + exam.title.dropFirst())
                    .font(Typeface.serif(.callout, weight: .medium))
                    .foregroundStyle(Palette.ink)
                Text(result?.mention.map { "\($0.title) (\(result?.best ?? 0))" } ?? "Credited")
                    .font(Typeface.ui(.footnote))
                    .foregroundStyle(Palette.inkMuted)
            }
            Spacer()
            if ready {
                Button("Re-sit") { startExam(exam) }
                    .font(Typeface.ui(.footnote, weight: .semibold))
                    .foregroundStyle(Palette.pen)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var bacBlancRow: some View {
        let record = store.data.bacBlanc
        return VStack(alignment: .leading, spacing: 6) {
            Text("Bac blanc")
                .font(Typeface.serif(.body, weight: .semibold))
                .foregroundStyle(Palette.ink)
            Text(record.sittings == 0
                 ? "No class to win here, just a score to beat. Four rounds, all at Rapide."
                 : "Your best: \(record.best) out of 20 in \(record.sittings) \(record.sittings == 1 ? "sitting" : "sittings"). Beat it.")
                .font(Typeface.ui(.footnote))
                .foregroundStyle(Palette.inkMuted)
            Button { examRequest = ExamRequest(exam: .brevet, bacBlanc: true) } label: {
                Text(record.sittings == 0 ? "Passer le bac blanc" : "Encore un bac blanc")
            }
            .buttonStyle(InkButtonStyle(kind: .secondary))
        }
        .padding(.top, 4)
    }

    private func startExam(_ exam: ExamID) {
        switch exam.plan {
        case .numbers: store.lessonRequest = LessonRequest(entranceExam: true)
        case .rounds: examRequest = ExamRequest(exam: exam)
        }
    }

    // MARK: Streak

    private var streakBlock: some View {
        VStack(alignment: .leading, spacing: 14) {
            Hairline()
            Text("Your run")
                .font(Typeface.serif(.title2, weight: .semibold))
                .foregroundStyle(Palette.ink)
                .padding(.top, 6)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(store.streak)")
                    .font(Typeface.numeral(48, relativeTo: .title))
                    .foregroundStyle(Palette.ink)
                Text(store.streak == 1 ? "day" : "days")
                    .font(Typeface.serif(.title3))
                    .foregroundStyle(Palette.inkMuted)
                Spacer()
                Text("Best: \(store.data.streak.best)")
                    .font(Typeface.ui(.subheadline, weight: .semibold))
                    .foregroundStyle(Palette.inkMuted)
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                ForEach(store.lastDays(35)) { day in
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(fill(for: day))
                        .aspectRatio(1, contentMode: .fit)
                        .overlay {
                            if day.isToday {
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .strokeBorder(Palette.ink, lineWidth: 1.5)
                            }
                        }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Last 35 days. \(store.lastDays(35).filter { $0.done }.count) pages written.")
            Text("The last five weeks. Today is the outlined square.")
                .font(Typeface.ui(.caption))
                .foregroundStyle(Palette.inkMuted)

            VStack(alignment: .leading, spacing: 4) {
                Text("Streak freezes: \(store.freezesLeftThisMonth) of \(FreezeRules.monthlyAllowance) left this month")
                    .font(Typeface.ui(.subheadline, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                Text("A freeze (a mot d’excuse) covers one missed day so your run survives. You get three free every month. Unused ones don’t carry over.")
                    .font(Typeface.ui(.footnote))
                    .foregroundStyle(Palette.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 4)
        }
    }

    // MARK: Homework

    private var homeworkBlock: some View {
        let days = store.lastDays(14)
        let finished = Set(days.map { $0.id }.filter { QuestLog.quest(on: $0, in: store.data.quests)?.isDone == true })
        return VStack(alignment: .leading, spacing: 14) {
            Hairline()
            Text("Devoirs du jour")
                .font(Typeface.serif(.title2, weight: .semibold))
                .foregroundStyle(Palette.ink)
                .padding(.top, 6)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(finished.count)")
                    .font(Typeface.numeral(48, relativeTo: .title))
                    .foregroundStyle(Palette.ink)
                Text("of the last 14 days")
                    .font(Typeface.serif(.title3))
                    .foregroundStyle(Palette.inkMuted)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 10) {
                ForEach(days) { day in
                    let done = finished.contains(day.id)
                    Circle()
                        .strokeBorder(
                            done ? Palette.pen : Palette.ink.opacity(day.isToday ? 0.6 : 0.22),
                            style: StrokeStyle(lineWidth: done ? 2.5 : 1.5, dash: done ? [] : [3, 3])
                        )
                        .overlay {
                            if done {
                                Image(systemName: "checkmark")
                                    .font(.caption.weight(.heavy))
                                    .foregroundStyle(Palette.pen)
                            }
                        }
                        .aspectRatio(1, contentMode: .fit)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Daily homework done on \(finished.count) of the last 14 days.")
            Text("A stamp for every day you finished the daily quest. It’s optional and never affects your run.")
                .font(Typeface.ui(.footnote))
                .foregroundStyle(Palette.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func fill(for day: DayCell) -> Color {
        if day.done { return Palette.pen }
        if day.excused { return Palette.marker.opacity(0.8) }
        return Palette.ink.opacity(0.08)
    }

    // MARK: Marks

    private var bulletinBlock: some View {
        let recent = Array(store.data.bulletins.suffix(6).reversed())
        return VStack(alignment: .leading, spacing: 0) {
            Hairline()
            Text("Bulletins")
                .font(Typeface.serif(.title2, weight: .semibold))
                .foregroundStyle(Palette.ink)
                .padding(.vertical, 12)
            if recent.isEmpty {
                Text("Your first bulletin arrives on the Monday after your first week.")
                    .font(Typeface.ui(.footnote))
                    .foregroundStyle(Palette.inkMuted)
            } else {
                ForEach(recent) { bulletin in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(weekLabel(bulletin.week))
                                .font(Typeface.ui(.subheadline))
                                .foregroundStyle(Palette.inkMuted)
                            Spacer()
                            Text("\(bulletin.grade)/20")
                                .font(Typeface.numeral(26, relativeTo: .title2))
                                .foregroundStyle(Palette.pen)
                        }
                        Text(bulletin.remark.french)
                            .font(Typeface.hand(22, relativeTo: .title3))
                            .foregroundStyle(Palette.pen)
                        Text(bulletin.remark.english)
                            .font(Typeface.ui(.footnote))
                            .foregroundStyle(Palette.inkMuted)
                        Text(bulletin.summaryLine)
                            .font(Typeface.ui(.footnote))
                            .foregroundStyle(Palette.inkMuted)
                    }
                    .padding(.vertical, 10)
                    .accessibilityElement(children: .combine)
                    Hairline()
                }
                Text("Days written 30%, daily quests 30%, Friday test 40%. Freeze days don’t count against you.")
                    .font(Typeface.ui(.footnote))
                    .foregroundStyle(Palette.inkMuted)
                    .padding(.top, 10)
            }
        }
    }

    @ViewBuilder
    private var classmatesBlock: some View {
        if store.data.showClass {
            VStack(alignment: .leading, spacing: 10) {
                Hairline()
                HStack(alignment: .firstTextBaseline) {
                    Text("La classe")
                        .font(Typeface.serif(.title2, weight: .semibold))
                        .foregroundStyle(Palette.ink)
                    Spacer()
                    Text("imaginary classmates")
                        .font(Typeface.ui(.caption2))
                        .foregroundStyle(Palette.inkMuted)
                }
                .padding(.top, 12)
                if let last = store.lastClassWeek {
                    let rank = ClassmateRules.rank(of: last.bulletin, in: last.result)
                    Text("Last week you came \(ordinal(rank)) of 10.")
                        .font(Typeface.serif(.body, weight: .semibold))
                        .foregroundStyle(Palette.ink)
                    if let chase = store.classChase() {
                        Text(chaseSentence(chase.target, chase.need))
                            .font(Typeface.ui(.footnote))
                            .foregroundStyle(Palette.inkMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text("First in the class, and at your best. Keep going.")
                            .font(Typeface.ui(.footnote))
                            .foregroundStyle(Palette.inkMuted)
                    }
                } else {
                    Text("Your class appears after your first bulletin, on a Monday.")
                        .font(Typeface.ui(.footnote))
                        .foregroundStyle(Palette.inkMuted)
                }
                Button { showClass = true } label: { Text("Voir la classe") }
                    .buttonStyle(InkButtonStyle(kind: .secondary))
            }
            .sheet(isPresented: $showClass) {
                ClassView().environmentObject(store)
            }
        }
    }

    private func ordinal(_ rank: Int) -> String {
        switch rank {
        case 1: return "1st"
        case 2: return "2nd"
        case 3: return "3rd"
        default: return "\(rank)th"
        }
    }

    private func chaseSentence(_ target: ChaseTarget, _ need: ChaseNeed) -> String {
        let goal: String
        switch target {
        case .classmate(let name, let grade): goal = "\(name)’s \(grade) out of 20"
        case .yourBest(let grade): goal = "your best week, \(grade) out of 20"
        }
        switch need {
        case .need(let right):
            return "To reach \(goal) this week you need \(right) out of 10 on Friday’s test, if you write every page and quest from now on."
        case .onTrack:
            return "You’re on track to reach \(goal) this week. Keep it up."
        case .outOfReach:
            return "\(goal.prefix(1).uppercased() + goal.dropFirst()) is out of reach this week, but every page still raises your mark."
        }
    }

    private func weekLabel(_ week: String) -> String {
        guard let start = DayKey.date(from: week),
              let end = DayKey.date(from: DayKey.adding(6, to: week)) else { return week }
        let style = Date.FormatStyle.dateTime.day().month(.abbreviated)
        return "\(start.formatted(style)) to \(end.formatted(style))"
    }

    private var marksBlock: some View {
        let recent = Array(store.data.sessions.suffix(6).reversed())
        return VStack(alignment: .leading, spacing: 0) {
            Hairline()
            Text("Recent marks")
                .font(Typeface.serif(.title2, weight: .semibold))
                .foregroundStyle(Palette.ink)
                .padding(.vertical, 12)
            if recent.isEmpty {
                Text("Your marks will appear here after your first page.")
                    .font(Typeface.ui(.footnote))
                    .foregroundStyle(Palette.inkMuted)
            } else {
                ForEach(recent) { log in
                    HStack {
                        Text(dayLabel(log.day))
                            .font(Typeface.ui(.subheadline))
                            .foregroundStyle(Palette.inkMuted)
                        Spacer()
                        if log.torn {
                            Text("Torn page")
                                .font(Typeface.hand(22, relativeTo: .title3))
                                .foregroundStyle(Palette.pen)
                        } else {
                            if log.guided {
                                Text("guided")
                                    .font(Typeface.ui(.caption))
                                    .foregroundStyle(Palette.inkMuted)
                            }
                            Text("\(log.grade)/20")
                                .font(Typeface.numeral(26, relativeTo: .title2))
                                .foregroundStyle(Palette.pen)
                        }
                    }
                    .padding(.vertical, 10)
                    .accessibilityElement(children: .combine)
                    Hairline()
                }
            }
        }
    }

    private func dayLabel(_ key: String) -> String {
        guard let date = DayKey.date(from: key) else { return key }
        return date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }

    // MARK: Gommettes

    private var gommettesBlock: some View {
        let earned = store.data.gommettes.count
        return VStack(alignment: .leading, spacing: 14) {
            Hairline()
            HStack(alignment: .firstTextBaseline) {
                Text("Gommettes")
                    .font(Typeface.serif(.title2, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                Spacer()
                Text("\(earned) of \(Gommettes.all.count)")
                    .font(Typeface.ui(.subheadline))
                    .foregroundStyle(Palette.inkMuted)
            }
            .padding(.top, 6)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: 3), spacing: 18) {
                ForEach(Gommettes.all) { def in
                    let unlocked = store.data.gommettes[def.id] != nil
                    VStack(spacing: 6) {
                        GommetteBadge(def: def, unlocked: unlocked, size: 60)
                        Text(def.title)
                            .font(Typeface.ui(.caption, weight: .semibold))
                            .foregroundStyle(unlocked ? Palette.ink : Palette.inkMuted)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                        Text(def.detail)
                            .font(Typeface.ui(.caption2))
                            .foregroundStyle(Palette.inkMuted)
                            .multilineTextAlignment(.center)
                            .lineLimit(3)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    // MARK: What's next

    private var nextBlock: some View {
        VStack(alignment: .leading, spacing: 12) {
            Hairline()
            Text("À suivre")
                .font(Typeface.hand(30, relativeTo: .title2))
                .foregroundStyle(Palette.pen)
                .padding(.top, 6)
            Text("Counting, phone numbers, prices and the clock are in. Here is what comes next.")
                .font(Typeface.ui(.footnote))
                .foregroundStyle(Palette.inkMuted)
            ForEach(upcoming, id: \.title) { item in
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(Typeface.serif(.body, weight: .semibold))
                        .foregroundStyle(Palette.ink)
                    Text(item.detail)
                        .font(Typeface.ui(.footnote))
                        .foregroundStyle(Palette.inkMuted)
                }
                .padding(.vertical, 4)
            }
        }
    }

    private var upcoming: [(title: String, detail: String)] {
        [
            ("Years", "Famous years like 1789 and 2026, said the French way."),
            ("Lycée and the class", "2nde to Terminale, and a class to compete in.")
        ]
    }
}
