import Foundation
import SwiftUI

/// A request to open the lesson screen.
struct LessonRequest: Identifiable {
    let id = UUID()
    /// Practise one chapter only. Nil builds the adaptive daily page.
    var chapter: Int? = nil
    /// Numbers that must appear first (used after a torn page).
    var forced: [Int] = []
    /// Take the test-out for this chapter instead of a normal page.
    var testOutChapter: Int? = nil
    /// Take the Friday test for the weekly bulletin.
    var weeklyTest = false
    /// Take the entrance exam for 6e.
    var entranceExam = false
}

struct LessonSummary {
    let grade: Int
    let pointsEarned: Int
    let streak: Int
    let isDailyPage: Bool
    let guided: Bool
    let newGommettes: [GommetteDef]
    let leveledUpTo: SchoolLevel?
    /// True when a streak freeze covered missed days to save the run.
    let excuseUsed: Bool
    let failed: [Int]
    /// Bonus points from finishing the daily quest with this page (0 if it didn't).
    let questReward: Int
}

/// The result of a chapter test-out.
struct TestOutSummary {
    let chapter: Chapter
    let passed: Bool
    let correct: Int
    let total: Int
    /// The chapter this pass opened, if any.
    let unlocked: Chapter?
    let failed: [Int]
}

/// The result of the Friday test.
struct WeeklyTestSummary {
    let correct: Int
    let total: Int
    let failed: [Int]
}

enum TestOutStatus {
    case available
    case chapterLocked
    case alreadyCleared
    case triedToday
}

enum ReminderResult { case on, off, denied }

struct DayCell: Identifiable {
    let id: String
    let date: Date?
    let done: Bool
    let excused: Bool
    let isToday: Bool
}

@MainActor
final class AppStore: ObservableObject {
    @Published private(set) var data: AppData
    @Published private(set) var todayKey: String
    @Published var lessonRequest: LessonRequest?
    /// A number a widget asked to open. The Tableau shows it, then clears this.
    @Published var pendingNumber: Int?

    static let storageKey = "francnumero.appdata.v1"
    /// Saved data that could not be read is parked here instead of being overwritten.
    static let unreadableKey = "francnumero.appdata.unreadable"
    /// The profile that was replaced by the last restore from a backup.
    static let beforeRestoreKey = "francnumero.appdata.beforerestore"

    init() {
        data = Self.load()
        todayKey = DayKey.key(for: Date())
        closeWeeks()
        startClasses()
        awardFounder()
    }

    // MARK: Persistence

    /// Reads the saved profile. If something is saved but can't be decoded (for example after a
    /// change to one of the models), the raw bytes are copied to `unreadableKey` before a blank
    /// profile is returned, so the next save can't destroy the learner's only copy. The first
    /// unreadable copy is kept; later ones don't replace it.
    static func load(from defaults: UserDefaults = .standard) -> AppData {
        guard let raw = defaults.data(forKey: storageKey) else { return AppData() }
        if let decoded = try? JSONDecoder().decode(AppData.self, from: raw) { return decoded }
        if defaults.data(forKey: unreadableKey) == nil {
            defaults.set(raw, forKey: unreadableKey)
        }
        return AppData()
    }

    private func mutate(_ change: (inout AppData) -> Void) {
        var copy = data
        change(&copy)
        data = copy
        if let raw = try? JSONEncoder().encode(copy) {
            UserDefaults.standard.set(raw, forKey: Self.storageKey)
        }
        WidgetSync.write(self)
    }

    /// Rewrites the widgets' snapshot and asks them to redraw.
    func refreshWidgets() {
        WidgetSync.write(self)
        WidgetSync.reload()
    }

    func refreshDay() {
        let now = DayKey.key(for: Date())
        if now != todayKey {
            todayKey = now
            refreshWidgets()
        }
        closeWeeks()
        startClasses()
        awardFounder()
    }

    // MARK: The virtual class

    /// Works out the class's results for every report card that doesn't have them yet.
    func syncClass() {
        guard data.hasOnboarded else { return }
        let missing = data.bulletins.filter { bulletin in !data.classResults.contains { $0.week == bulletin.week } }
        guard !missing.isEmpty else { return }
        let key = classStanding.current?.rawValue ?? "diplômé"
        let seed = data.classSeed ?? Int.random(in: 1..<Int(Int32.max))
        mutate { d in
            d.classSeed = seed
            for bulletin in missing.sorted(by: { $0.week < $1.week }) {
                let before = d.bulletins.filter { $0.week < bulletin.week }.map { $0.grade }
                let weeksIn = d.classResults.filter { $0.key == key }.count
                d.classResults.append(ClassmateRules.makeResult(week: bulletin.week, key: key, seed: seed,
                                                                weeksIn: weeksIn, recentGrades: before))
                d.classResults.sort { $0.week < $1.week }
            }
            if d.classResults.count > BulletinRules.weeksKept {
                d.classResults.removeFirst(d.classResults.count - BulletinRules.weeksKept)
            }
        }
    }

    func setShowWords(_ on: Bool) {
        mutate { $0.showWords = on }
    }

    func setShowClass(_ on: Bool) {
        mutate { $0.showClass = on }
    }

    /// Last week's report card and the class for the same week, if both exist.
    var lastClassWeek: (bulletin: Bulletin, result: ClassWeekResult)? {
        guard let result = data.classResults.last,
              let bulletin = data.bulletins.first(where: { $0.week == result.week }) else { return nil }
        return (bulletin, result)
    }

    /// The mark to chase this week, and what it takes to reach it.
    func classChase() -> (target: ChaseTarget, need: ChaseNeed)? {
        guard let last = lastClassWeek else { return nil }
        let best = data.bulletins.map { $0.grade }.max() ?? last.bulletin.grade
        guard let target = ClassmateRules.target(yourLast: last.bulletin.grade, members: last.result.members,
                                                 yourBest: best) else { return nil }
        let week = BulletinRules.weekStart(of: todayKey)
        let need = ClassmateRules.need(target: target.grade, week: week, today: todayKey,
                                       completed: Set(data.completedDays), excused: Set(data.excusedDays),
                                       questsDone: Set(data.quests.filter { $0.isDone }.map { $0.day }),
                                       firstDay: data.completedDays.min(), testTaken: data.weeklyTests[week])
        return (target, need)
    }

    // MARK: Classes and exams

    var chapterCleared: [Bool] {
        Curriculum.chapters.map { Curriculum.isCleared($0, records: data.records) }
    }

    var classStanding: ClassStanding {
        ClassRules.standing(chapterCleared: chapterCleared, exams: data.exams)
    }

    func examEligibility(_ exam: ExamID, scenes: SceneData) -> ExamEligibility {
        ClassRules.eligibility(for: exam, chapterCleared: chapterCleared, exams: data.exams, scenes: scenes)
    }

    /// Saves an exam sitting and says how it went.
    func recordExam(_ exam: ExamID, grade: Int) -> ExamOutcome {
        var results = data.exams
        let outcome = ClassRules.record(&results, exam: exam, grade: grade, day: todayKey)
        let day = todayKey
        let stickers = ClassRules.gommettes(earnedBy: outcome, exam: exam)
        mutate { d in
            d.exams = results
            for id in stickers where d.gommettes[id] == nil { d.gommettes[id] = day }
        }
        return outcome
    }

    /// Saves a bac blanc (open once the brevet is passed) and says how it went.
    func recordBacBlanc(grade: Int) -> ExamOutcome {
        var record = data.bacBlanc
        let outcome = ClassRules.recordBacBlanc(&record, grade: grade)
        let day = todayKey
        let stickers = ClassRules.gommettes(earnedBy: outcome, exam: .brevet)
        mutate { d in
            d.bacBlanc = record
            for id in stickers where d.gommettes[id] == nil { d.gommettes[id] = day }
        }
        return outcome
    }

    /// The Fondateur gommette goes to learners who were credited with the entrance exam. Checked at
    /// every start, so learners credited before the sticker existed get it too.
    func awardFounder() {
        guard data.exams[ExamID.entree.rawValue]?.credit == true, data.gommettes["fondateur"] == nil else { return }
        let day = todayKey
        mutate { $0.gommettes["fondateur"] = day }
    }

    /// Runs once per profile, when classes first appear. A learner who had already cleared every
    /// chapter is credited with the entrance exam.
    func startClasses() {
        guard data.hasOnboarded, data.classesStarted == nil else { return }
        let cleared = chapterCleared
        let day = todayKey
        var results = data.exams
        ClassRules.creditExistingLearner(chapterCleared: cleared, exams: &results)
        mutate { d in
            d.exams = results
            d.classesStarted = day
        }
    }

    /// Writes the report card for every finished week that doesn't have one. It waits while a
    /// freeze decision is pending, because a freeze would change those days.
    func closeWeeks() {
        defer { syncClass() }
        guard data.hasOnboarded, streakStatus != .protected else { return }
        // Grading starts with the week this first runs in. Older weeks had no test or quests.
        let thisWeek = BulletinRules.weekStart(of: todayKey)
        if data.bulletinsFrom == nil {
            mutate { d in
                d.bulletinsFrom = thisWeek
                d.bulletins = BulletinRules.withoutUnfairBackfill(d.bulletins, gradingStarts: thisWeek)
            }
        }
        let weeks = BulletinRules.weeksToClose(today: todayKey, existing: data.bulletins,
                                               firstDay: data.completedDays.min(), notBefore: data.bulletinsFrom)
        guard !weeks.isEmpty else { return }
        mutate { d in
            for week in weeks {
                d.bulletins.append(BulletinRules.make(
                    week: week, completed: Set(d.completedDays), excused: Set(d.excusedDays), quests: d.quests,
                    testCorrect: d.weeklyTests[week], firstDay: d.completedDays.min()))
            }
            d.bulletins.sort { $0.week < $1.week }
            if d.bulletins.count > BulletinRules.weeksKept { d.bulletins.removeFirst(d.bulletins.count - BulletinRules.weeksKept) }
        }
    }

    // MARK: Derived state

    var streak: Int { StreakEngine.displayStreak(data.streak, today: todayKey, excused: data.excusedDays) }
    var streakStatus: StreakStatus { StreakEngine.status(data.streak, today: todayKey, excused: data.excusedDays) }

    // MARK: Streak freezes

    /// The missed days a freeze could cover right now, or nil when there's nothing to offer.
    var freezeOffer: [String]? {
        FreezeRules.coverableDays(data.streak, today: todayKey, excused: data.excusedDays)
    }

    var freezesLeftThisMonth: Int {
        FreezeRules.left(inMonth: FreezeRules.monthKey(todayKey), excused: data.excusedDays)
    }

    /// Covers the missed days so the run carries on from yesterday.
    func useFreezes() {
        guard let days = freezeOffer else { return }
        let yesterday = DayKey.adding(-1, to: todayKey)
        mutate { d in
            for day in days where !d.excusedDays.contains(day) { d.excusedDays.append(day) }
            d.streak.lastDay = yesterday
        }
        refreshWidgets()
        closeWeeks()
    }

    /// The learner chose to let the run go.
    func declineFreezes() {
        mutate { d in
            d.streak.current = 0
            d.streak.lastDay = nil
        }
        refreshWidgets()
        closeWeeks()
    }
    var completedToday: Bool { data.completedDays.contains(todayKey) }

    var tornToday: Int { data.tornDay == todayKey ? data.tornCount : 0 }
    var lessonMode: LessonEngine.Mode { tornToday >= 2 ? .guided : .standard }

    var level: SchoolLevel { Levels.level(for: data.points) }
    var levelProgress: Double { Levels.progress(for: data.points) }

    var unlockedNumbers: [Int] { Curriculum.numbers(unlockedCount: data.unlockedCount) }

    var dueCount: Int {
        unlockedNumbers.filter { data.records[$0].isDue(today: todayKey) }.count
    }

    var newCount: Int {
        min(SessionBuilder.maxNew, unlockedNumbers.filter { data.records[$0].seen == 0 }.count)
    }

    var solidCount: Int {
        data.records.filter { $0.level == .solid || $0.level == .mastered }.count
    }

    func isUnlocked(_ chapter: Chapter) -> Bool { chapter.id < data.unlockedCount }

    func progress(of chapter: Chapter) -> Double {
        Curriculum.progress(of: chapter, records: data.records)
    }

    func level(of number: Int) -> MasteryLevel {
        data.records.indices.contains(number) ? data.records[number].level : .unseen
    }

    /// The most recent days, oldest first, ending today.
    func lastDays(_ count: Int) -> [DayCell] {
        (0..<count).reversed().map { offset in
            let key = DayKey.adding(-offset, to: todayKey)
            return DayCell(
                id: key,
                date: DayKey.date(from: key),
                done: data.completedDays.contains(key),
                excused: data.excusedDays.contains(key),
                isToday: offset == 0
            )
        }
    }

    /// This week, Monday to Sunday, like the bulletin. Days still to come show as empty.
    func thisWeek() -> [DayCell] {
        BulletinRules.days(of: BulletinRules.weekStart(of: todayKey)).map { key in
            DayCell(
                id: key,
                date: DayKey.date(from: key),
                done: data.completedDays.contains(key),
                excused: data.excusedDays.contains(key),
                isToday: key == todayKey
            )
        }
    }

    // MARK: Building lessons

    func makeLesson(for request: LessonRequest) -> LessonEngine {
        var rng = SystemRandomNumberGenerator()
        let audio = SpeechService.shared.isAvailable

        if let c = request.testOutChapter, Curriculum.chapters.indices.contains(c) {
            let exercises = SessionBuilder.buildTest(
                pool: Curriculum.chapters[c].numbers,
                audioAvailable: audio,
                using: &rng
            )
            return LessonEngine(exercises: exercises, mode: .test)
        }

        if request.entranceExam {
            let numbers = ClassRules.entranceNumbers(using: &rng)
            return LessonEngine(exercises: SessionBuilder.buildTest(pool: numbers, audioAvailable: audio, using: &rng),
                                mode: .test)
        }

        if request.weeklyTest {
            let numbers = BulletinRules.testNumbers(unlocked: unlockedNumbers, records: data.records,
                                                    today: todayKey, using: &rng)
            let exercises = SessionBuilder.buildTest(pool: numbers, audioAvailable: audio, using: &rng)
            return LessonEngine(exercises: exercises, mode: .test)
        }

        // The daily page carries today's quest numbers, so the quest can always be finished.
        var forced = request.forced
        if request.chapter == nil {
            ensureTodayQuest()
            forced += todayQuest?.pendingNumbers ?? []
        }

        let pool: [Int]
        if let c = request.chapter, Curriculum.chapters.indices.contains(c) {
            pool = Curriculum.chapters[c].numbers
        } else {
            pool = unlockedNumbers
        }
        let exercises = SessionBuilder.build(
            pool: pool,
            records: data.records,
            today: todayKey,
            forced: forced,
            audioAvailable: audio,
            needsSpellingCard: !data.hasSeenSpellingRules,
            using: &rng
        )
        if exercises.contains(where: { $0.kind == .spelling }) {
            mutate { $0.hasSeenSpellingRules = true }
        }
        return LessonEngine(exercises: exercises, mode: lessonMode)
    }

    // MARK: Friday test

    /// A learner who hasn't written a first page isn't tested yet.
    var weeklyTestStatus: WeeklyTestStatus {
        data.completedDays.isEmpty ? .notYet : BulletinRules.testStatus(today: todayKey, tests: data.weeklyTests)
    }

    /// Saves the Friday test's mark for the bulletin. It gives no points and doesn't touch the run.
    /// A test closed halfway saves nothing, so it can be started again.
    func completeWeeklyTest(_ engine: LessonEngine) -> WeeklyTestSummary {
        let correct = min(engine.correctCount, BulletinRules.testQuestions)
        if case .available(let week) = weeklyTestStatus {
            mutate { $0.weeklyTests[week] = correct }
        }
        return WeeklyTestSummary(correct: correct, total: engine.gradedCount, failed: engine.failedNumbers)
    }

    // MARK: Test-out

    func testOutStatus(for chapter: Chapter) -> TestOutStatus {
        if !isUnlocked(chapter) { return .chapterLocked }
        if Curriculum.isCleared(chapter, records: data.records) { return .alreadyCleared }
        if data.testOutDay[String(chapter.id)] == todayKey { return .triedToday }
        return .available
    }

    /// Scores a test-out. Passing counts the chapter's untouched numbers as known (they come back in
    /// reviews) and opens the next chapter. A test-out is not a lesson: no points, no streak.
    func completeTestOut(_ engine: LessonEngine, chapterID: Int) -> TestOutSummary {
        let chapter = Curriculum.chapters[min(max(0, chapterID), Curriculum.chapters.count - 1)]
        let correct = engine.correctCount
        let total = engine.gradedCount
        let passed = correct >= SessionBuilder.testPassMark
        let today = todayKey
        let unlockedBefore = data.unlockedCount
        let missedNow = Set(engine.failedNumbers)

        mutate { d in
            d.testOutDay[String(chapter.id)] = today
            guard passed else { return }
            // Passing says "you know this chapter": numbers the test didn't contradict count as known
            // (they still come back in reviews). Only the ones just missed stay marked as shaky.
            for n in chapter.numbers where !missedNow.contains(n) {
                if d.records[n].seen == 0 || d.records[n].box == 0 {
                    d.records[n].seen = max(1, d.records[n].seen)
                    d.records[n].box = 1
                    d.records[n].due = DayKey.adding(2, to: today)
                    d.records[n].lastSeen = today
                }
            }
            Self.advanceUnlocks(&d)
        }

        refreshWidgets()

        let opened: Chapter? = (passed && data.unlockedCount > unlockedBefore)
            ? Curriculum.chapters[unlockedBefore]
            : nil
        return TestOutSummary(
            chapter: chapter,
            passed: passed,
            correct: correct,
            total: total,
            unlocked: opened,
            failed: engine.failedNumbers
        )
    }

    // MARK: Recording progress

    /// Called after every graded answer so partial pages still teach the app something.
    func record(_ result: ExerciseResult) {
        let today = todayKey
        ensureTodayQuest()   // before the answer is recorded, so the quest sees the numbers as they were
        mutate { d in
            d.records[result.number].apply(result.outcome, today: today)
            Self.advanceUnlocks(&d)
        }
        applyQuest(.answer(number: result.number, kind: result.kind, outcome: result.outcome))
    }

    func registerTear() {
        let today = todayKey
        mutate { d in
            if d.tornDay == today { d.tornCount += 1 } else { d.tornDay = today; d.tornCount = 1 }
            d.sessions.append(SessionLog(day: today, grade: 0, points: 0, torn: true, guided: false))
            Self.trim(&d)
        }
        refreshWidgets()
    }

    /// Banks a finished page: points, streak, log, stickers.
    func completeLesson(_ engine: LessonEngine) -> LessonSummary {
        releaseDayOffCover()
        let today = todayKey
        let isDaily = !completedToday
        let earned = Int((Double(engine.points) * (isDaily ? 1.0 : 0.5)).rounded())
        let levelBefore = Levels.level(for: data.points)
        let rebound = tornToday > 0
        let guided = engine.mode == .guided
        let grade = engine.grade

        // If the learner skipped the freeze offer and wrote a page anyway, protect the run for them.
        let frozenDays = freezeOffer
        let yesterday = DayKey.adding(-1, to: today)
        var stickers: [String] = []

        mutate { d in
            d.points += earned
            if let days = frozenDays {
                for day in days where !d.excusedDays.contains(day) { d.excusedDays.append(day) }
                d.streak.lastDay = yesterday
            }
            d.streak = StreakEngine.complete(d.streak, today: today).state
            if !d.completedDays.contains(today) { d.completedDays.append(today) }
            d.sessions.append(SessionLog(day: today, grade: grade, points: earned, torn: false, guided: guided))
            Self.trim(&d)
            stickers = Self.awardGommettes(&d, today: today, grade: grade, rebound: rebound)
        }

        // A guided page counts as a page, but never as a clean or high-scoring one.
        let questReward = applyQuest(.page(grade: guided ? min(grade, QuestRules.pageMarkNeeded - 1) : grade,
                                           ratures: guided ? 1 : engine.ratures))

        let levelAfter = Levels.level(for: data.points)
        scheduleNotifications()
        refreshWidgets()

        return LessonSummary(
            grade: grade,
            pointsEarned: earned,
            streak: data.streak.current,
            isDailyPage: isDaily,
            guided: guided,
            newGommettes: stickers.compactMap { Gommettes.def(for: $0) },
            leveledUpTo: levelAfter != levelBefore ? levelAfter : nil,
            excuseUsed: frozenDays != nil,
            failed: engine.failedNumbers,
            questReward: questReward
        )
    }

    /// Points for each mark out of 20 on a scene round, so a perfect round is worth 100.
    static let scenePointsPerMark = 5

    /// Banks a finished scene round. It counts as a page: points, the run, the day's log and stickers.
    /// (The freeze handling mirrors `completeLesson`.)
    func completeSceneRound(grade: Int, pardons: Int = 0, peeked: Bool = false) -> SceneReward {
        releaseDayOffCover()
        let today = todayKey
        let isDaily = !completedToday
        let full = Double(grade * Self.scenePointsPerMark)
        let earned = Int((full * (isDaily ? 1.0 : 0.5)).rounded())

        let frozenDays = freezeOffer
        let yesterday = DayKey.adding(-1, to: today)

        mutate { d in
            d.points += earned
            if let days = frozenDays {
                for day in days where !d.excusedDays.contains(day) { d.excusedDays.append(day) }
                d.streak.lastDay = yesterday
            }
            d.streak = StreakEngine.complete(d.streak, today: today).state
            if !d.completedDays.contains(today) { d.completedDays.append(today) }
            d.sessions.append(SessionLog(day: today, grade: grade, points: earned, torn: false, guided: false))
            Self.trim(&d)
            _ = Self.awardGommettes(&d, today: today, grade: grade, rebound: false)
        }

        let questReward = applyQuest(.sceneRound(grade: grade, pardons: pardons, peeked: peeked))

        scheduleNotifications()
        refreshWidgets()
        return SceneReward(grade: grade, points: earned, isDaily: isDaily, streak: data.streak.current,
                           questReward: questReward)
    }

    // MARK: - Daily quest

    /// Today's quest, if it has been set.
    var todayQuest: QuestRecord? {
        QuestLog.quest(on: todayKey, in: data.quests)
    }

    /// Sets today's quest if it hasn't been set yet. Safe to call as often as you like.
    func ensureTodayQuest() {
        let today = todayKey
        guard QuestLog.quest(on: today, in: data.quests) == nil else { return }
        let updated = QuestLog.ensuring(
            data.quests, day: today, yesterday: DayKey.adding(-1, to: today),
            context: questContext
        )
        mutate { $0.quests = updated }
        WidgetSync.reload()
    }

    private var questContext: QuestContext {
        QuestContext(
            scenesOpen: (unlockedNumbers.last ?? 0) >= SceneKind.phone.minimumUnlocked,
            voiceAvailable: SpeechService.shared.isAvailable,
            shakiest: QuestPlanner.shakiest(records: data.records, unlocked: unlockedNumbers)
        )
    }

    /// Today's quest and the next two weeks', without saving anything.
    var upcomingQuests: [QuestRecord] {
        guard data.hasOnboarded else { return [] }
        return QuestLog.upcoming(data.quests, from: todayKey, days: 14, context: questContext)
    }

    /// Moves today's quest forward. Returns the bonus points paid if this event finished it, otherwise 0.
    @discardableResult
    private func applyQuest(_ event: QuestEvent) -> Int {
        ensureTodayQuest()
        let result = QuestLog.applying(event, to: data.quests, day: todayKey)
        guard result.log != data.quests else { return 0 }
        mutate { d in
            d.quests = result.log
            d.points += result.paid
        }
        return result.paid
    }

    private static func advanceUnlocks(_ d: inout AppData) {
        while d.unlockedCount < Curriculum.chapters.count,
              Curriculum.isCleared(Curriculum.chapters[d.unlockedCount - 1], records: d.records) {
            d.unlockedCount += 1
        }
    }

    private static func trim(_ d: inout AppData) {
        if d.sessions.count > 60 { d.sessions.removeFirst(d.sessions.count - 60) }
        if d.completedDays.count > 400 { d.completedDays.removeFirst(d.completedDays.count - 400) }
        if d.excusedDays.count > 100 { d.excusedDays.removeFirst(d.excusedDays.count - 100) }
    }

    private static func awardGommettes(_ d: inout AppData, today: String, grade: Int, rebound: Bool) -> [String] {
        var earned: [String] = []
        func award(_ id: String) {
            if d.gommettes[id] == nil {
                d.gommettes[id] = today
                earned.append(id)
            }
        }

        award("first")
        if d.streak.best >= 3 { award("run3") }
        if d.streak.best >= 7 { award("run7") }
        if d.streak.best >= 14 { award("run14") }
        if d.streak.best >= 30 { award("run30") }
        if grade == 20 { award("perfect") }
        if rebound { award("rebond") }

        for chapter in Curriculum.chapters {
            let answered = chapter.numbers.filter { d.records[$0].correct > 0 }.count
            let genuine = answered * 4 >= chapter.numbers.count * 3
            if genuine && Curriculum.isCleared(chapter, records: d.records) {
                award("chapter\(chapter.id)")
            }
        }
        if d.records.allSatisfy({ $0.box >= 3 }) { award("cent") }
        return earned
    }

    // MARK: Onboarding & settings

    func completeOnboarding(startIndex: Int) {
        let option = Curriculum.startOptions[min(max(0, startIndex), Curriculum.startOptions.count - 1)]
        let today = todayKey
        mutate { d in
            d.hasOnboarded = true
            d.unlockedCount = option.unlockedCount
            // Chapters before the starting point are assumed known and get checked in reviews.
            for chapter in Curriculum.chapters where chapter.id < option.unlockedCount - 1 {
                for n in chapter.numbers {
                    d.records[n].seen = 1
                    d.records[n].box = 1
                    d.records[n].due = today
                    d.records[n].lastSeen = today
                }
            }
        }
        refreshWidgets()
    }

    func setAutoPlay(_ on: Bool) {
        mutate { $0.autoPlayAudio = on }
    }

    /// "Unlock all" is for learners who have progressed well beyond the beginner levels.
    var canUnlockAll: Bool { data.points >= Levels.unlockAllLevel.threshold }

    func unlockAllChapters() {
        guard canUnlockAll else { return }
        mutate { $0.unlockedCount = Curriculum.chapters.count }
    }

    func setSoundEffects(_ on: Bool) {
        mutate { $0.soundEffects = on }
    }

    func setHaptics(_ on: Bool) {
        mutate { $0.haptics = on }
    }

    func playEffect(_ effect: SoundEffect) {
        if data.soundEffects { SoundEffects.shared.play(effect) }
    }

    func playHaptic(_ pattern: HapticPattern) {
        if data.haptics { HapticsService.shared.play(pattern) }
    }

    /// The whole profile as a backup file's bytes.
    func backupData(scenes: SceneData) -> Data? {
        try? Backup.encode(profile: data, scenes: scenes)
    }

    /// Replaces the profile with a backup's. The current one is kept aside first.
    func restore(_ backup: Backup) {
        if let raw = try? JSONEncoder().encode(data) {
            UserDefaults.standard.set(raw, forKey: Self.beforeRestoreKey)
        }
        mutate { $0 = backup.profile }
        todayKey = DayKey.key(for: Date())
        refreshWidgets()
        Task {
            // A new phone hasn't allowed notifications yet, so ask again if reminders were on.
            let reminder = data.reminder
            if reminder.enabled {
                _ = await setReminder(enabled: true, hour: reminder.hour, minute: reminder.minute)
            } else {
                await syncNotifications()
            }
        }
    }

    func resetEverything() {
        mutate { $0 = AppData() }
        refreshWidgets()
        Task { await NotificationManager.refresh(enabled: false, hour: 19, minute: 0, streak: 0, quietToday: false) }
    }

    // MARK: Reminders

    func setReminder(enabled: Bool, hour: Int, minute: Int) async -> ReminderResult {
        if enabled {
            let granted = await NotificationManager.requestAuthorizationIfNeeded()
            if !granted {
                mutate { $0.reminder.enabled = false }
                await syncNotifications()
                return .denied
            }
        }
        mutate { $0.reminder = ReminderSettings(enabled: enabled, hour: hour, minute: minute) }
        await syncNotifications()
        return enabled ? .on : .off
    }

    func syncNotifications() async {
        if data.reminder.enabled && data.hasOnboarded { ensureTodayQuest() }
        let quests = Dictionary(upcomingQuests.filter { !$0.isDone }.map { ($0.day, $0.shortTask) },
                                uniquingKeysWith: { first, _ in first })
        await NotificationManager.refresh(
            enabled: data.reminder.enabled,
            hour: data.reminder.hour,
            minute: data.reminder.minute,
            streak: streak,
            quietToday: ReminderRules.quietToday(pageDone: completedToday, dayOff: data.dayOff, today: todayKey),
            quests: quests
        )
    }

    var isDayOff: Bool { data.dayOff == todayKey }

    /// Silences the rest of today's reminders. It doesn't touch the run: if no page is written, a
    /// streak freeze can cover the day when the learner is back, as for any missed day.
    func takeDayOff() {
        let today = todayKey
        let covers = dayOffCoversRun
        mutate { DayOffRules.apply(&$0, today: today, covers: covers) }
        refreshWidgets()
        scheduleNotifications()
    }

    func cancelDayOff() {
        releaseDayOffCover()
        mutate { $0.dayOff = nil }
        refreshWidgets()
        scheduleNotifications()
    }

    /// Whether taking today off would also keep the run: it's alive, nothing is waiting to be covered
    /// and a streak freeze is left.
    var dayOffCoversRun: Bool {
        DayOffRules.canCover(status: streakStatus, run: streak, freezesLeft: freezesLeftThisMonth, pageDone: completedToday)
    }

    /// Today is covered by a day off.
    var dayOffIsCovering: Bool { data.dayOffCover?.day == todayKey }

    /// Called before a page is recorded: a page written on a day off replaces the cover, so the page
    /// counts normally and the freeze goes back.
    private func releaseDayOffCover() {
        let today = todayKey
        guard data.dayOffCover != nil else { return }
        mutate { DayOffRules.release(&$0, today: today) }
    }

    func scheduleNotifications() {
        Task { await syncNotifications() }
    }
}
