import XCTest
@testable import FrancNumero

final class FrenchNumberTests: XCTestCase {
    func testTrickyNumbers() {
        let expected: [Int: String] = [
            0: "zéro", 16: "seize", 17: "dix-sept", 21: "vingt et un",
            71: "soixante et onze", 77: "soixante-dix-sept", 80: "quatre-vingts",
            81: "quatre-vingt-un", 91: "quatre-vingt-onze",
            99: "quatre-vingt-dix-neuf", 100: "cent"
        ]
        for (number, words) in expected {
            XCTAssertEqual(FrenchNumber.words(for: number), words)
        }
    }

    func testTokensRoundTrip() {
        for n in 0...100 {
            XCTAssertEqual(FrenchNumber.join(FrenchNumber.tokens(for: n)), FrenchNumber.words(for: n))
        }
    }

    func testAnatomy() {
        XCTAssertEqual(FrenchNumber.anatomy(for: 77).equation, "60 + 17 = 77")
        XCTAssertEqual(FrenchNumber.anatomy(for: 80).equation, "4 × 20 = 80")
        XCTAssertEqual(FrenchNumber.anatomy(for: 91).equation, "80 + 11 = 91")
        XCTAssertNil(FrenchNumber.anatomy(for: 12).equation)
    }
}

final class TypedAnswerTests: XCTestCase {
    func testAcceptedSpellings() {
        XCTAssertEqual(FrenchNumber.judge(typed: "soixante-dix-sept", for: 77), .correct)
        XCTAssertEqual(FrenchNumber.judge(typed: "  Soixante dix sept ", for: 77), .correct)
        XCTAssertEqual(FrenchNumber.judge(typed: "vingt-et-un", for: 21), .correct)
        XCTAssertEqual(FrenchNumber.judge(typed: "quatre-vingts", for: 80), .correct)
    }

    func testNearMissesAreForgiven() {
        guard case .nearMiss = FrenchNumber.judge(typed: "zero", for: 0) else { return XCTFail("accent slip") }
        guard case .nearMiss = FrenchNumber.judge(typed: "quatre-vingt", for: 80) else { return XCTFail("missing s") }
        guard case .nearMiss = FrenchNumber.judge(typed: "soixante-dix-sep", for: 77) else { return XCTFail("typo") }
    }

    func testAnotherRealNumberIsNeverForgiven() {
        XCTAssertEqual(FrenchNumber.judge(typed: "dix", for: 6), .wrong)   // six vs dix is one letter apart
        XCTAssertEqual(FrenchNumber.judge(typed: "sept", for: 77), .wrong)
        XCTAssertEqual(FrenchNumber.judge(typed: "", for: 5), .wrong)
    }

    func testSlowSpeechKeepsLiaisonsWhole() {
        XCTAssertEqual(FrenchNumber.speechSegments(for: 77), ["soixante", "dix-sept"])
        XCTAssertEqual(FrenchNumber.speechSegments(for: 71), ["soixante", "et onze"])
        XCTAssertEqual(FrenchNumber.speechSegments(for: 18), ["dix-huit"])
        XCTAssertEqual(FrenchNumber.speechSegments(for: 22), ["vingt-deux"])
        XCTAssertEqual(FrenchNumber.speechSegments(for: 91), ["quatre-vingt", "onze"])
    }
}

final class LessonEngineTests: XCTestCase {
    private func readExercise(_ n: Int) -> Exercise {
        var rng = SystemRandomNumberGenerator()
        return ExerciseFactory.make(number: n, kind: .read, using: &rng)
    }

    private func wrongAnswer(for exercise: Exercise) -> Answer {
        let wrong = exercise.choices.first { $0.number != exercise.number }!
        return .choice(wrong.number)
    }

    func testFirstMissIsFreeAndSecondChanceScoresHalf() {
        var engine = LessonEngine(exercises: [readExercise(5)], mode: .standard)
        engine.submit(wrongAnswer(for: engine.current!))
        XCTAssertEqual(engine.attempt, 2)
        XCTAssertEqual(engine.ratures, 0)
        engine.submit(.choice(5))
        XCTAssertEqual(engine.step, .resolved(.second))
        XCTAssertEqual(engine.points, 5)
    }

    func testThreeRaturesTearThePage() {
        var engine = LessonEngine(exercises: (3...8).map(readExercise), mode: .standard)
        for _ in 0..<3 {
            engine.submit(wrongAnswer(for: engine.current!))
            engine.submit(wrongAnswer(for: engine.current!))
            engine.next()
        }
        XCTAssertEqual(engine.step, .torn)
        XCTAssertEqual(engine.ratures, 3)
    }

    func testGuidedPagesNeverTear() {
        var engine = LessonEngine(exercises: (3...6).map(readExercise), mode: .guided)
        for _ in 0..<4 {
            engine.submit(wrongAnswer(for: engine.current!))
            engine.submit(wrongAnswer(for: engine.current!))
            engine.next()
        }
        XCTAssertEqual(engine.step, .finished)
        XCTAssertEqual(engine.ratures, 0)
    }

    func testOneTryQuestionFailsImmediately() {
        var exercise = readExercise(5)
        exercise.tries = 1
        var engine = LessonEngine(exercises: [exercise], mode: .standard)
        engine.submit(wrongAnswer(for: exercise))
        XCTAssertEqual(engine.step, .resolved(.failed))
        XCTAssertEqual(engine.ratures, 1)
    }

    func testTestModeIsOneTryNoPoints() {
        var engine = LessonEngine(exercises: (3...12).map(readExercise), mode: .test)
        for _ in 0..<10 {
            engine.submit(wrongAnswer(for: engine.current!))
            engine.next()
        }
        XCTAssertEqual(engine.step, .finished)   // never tears
        XCTAssertEqual(engine.points, 0)
    }

    func testNearMissCostsNothing() {
        var rng = SystemRandomNumberGenerator()
        let exercise = ExerciseFactory.make(number: 0, kind: .write, using: &rng)
        var engine = LessonEngine(exercises: [exercise], mode: .standard)
        engine.submit(.text("zero"))
        XCTAssertEqual(engine.attempt, 1)
        XCTAssertNotNil(engine.nearMissNote)
        engine.submit(.text("zéro"))
        XCTAssertEqual(engine.step, .resolved(.first))
    }

    func testProgressBarIsFullOnTheLastAnswer() {
        var engine = LessonEngine(exercises: (0..<4).map(readExercise), mode: .standard)
        XCTAssertEqual(engine.progress, 0)
        for _ in 0..<4 {
            engine.submit(.choice(engine.current!.number))
            if engine.isLast { XCTAssertEqual(engine.progress, 1) }
            engine.next()
        }
        XCTAssertEqual(engine.step, .finished)
    }

    func testGradeOutOfTwenty() {
        var engine = LessonEngine(exercises: (0..<10).map(readExercise), mode: .standard)
        for i in 0..<10 {
            let ex = engine.current!
            if i < 8 {
                engine.submit(.choice(ex.number))
            } else {
                engine.submit(wrongAnswer(for: ex))
                engine.submit(.choice(ex.number))
            }
            engine.next()
        }
        XCTAssertEqual(engine.grade, 18)   // 8 x 2 + 2 x 1 marks
    }
}

// MARK: - Streak

private let testCalendar: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC")!
    return c
}()

private func runState(current: Int = 5, last: String?) -> StreakState {
    var s = StreakState()
    s.current = current
    s.best = current
    s.lastDay = last
    return s
}

final class StreakTests: XCTestCase {
    private let cal = testCalendar

    func testFirstPageStartsARun() {
        let update = StreakEngine.complete(StreakState(), today: "2026-10-01", calendar: cal)
        XCTAssertEqual(update.state.current, 1)
        XCTAssertEqual(update.state.lastDay, "2026-10-01")
        XCTAssertTrue(update.increased)
    }

    func testConsecutiveDaysExtendTheRunAndEarnNothing() {
        var state = StreakState()
        var day = "2026-10-01"
        for _ in 0..<7 {
            state = StreakEngine.complete(state, today: day, calendar: cal).state
            day = DayKey.adding(1, to: day, calendar: cal)
        }
        XCTAssertEqual(state.current, 7)
        XCTAssertEqual(state.best, 7)
        XCTAssertEqual(state.excuses, 0)   // freezes are a monthly allowance now, not earned
    }

    func testSecondPageOnTheSameDayChangesNothing() {
        let s = runState(last: "2026-10-10")
        let update = StreakEngine.complete(s, today: "2026-10-10", calendar: cal)
        XCTAssertEqual(update.state, s)
        XCTAssertFalse(update.increased)
    }

    func testAMissedDayWithoutAFreezeRestartsTheRun() {
        let s = runState(last: "2026-10-10")
        let update = StreakEngine.complete(s, today: "2026-10-12", calendar: cal)
        XCTAssertEqual(update.state.current, 1)
        XCTAssertEqual(update.state.best, 5)
    }

    func testRunCarriesOnOnceAFreezeMovesLastDayToYesterday() {
        // The store applies a freeze by moving lastDay up to yesterday, then completes the page.
        var s = runState(last: "2026-10-10")
        s.lastDay = "2026-10-12"
        let update = StreakEngine.complete(s, today: "2026-10-13", calendar: cal)
        XCTAssertEqual(update.state.current, 6)
        XCTAssertEqual(update.state.best, 6)
    }

    func testStatusAndDisplayedStreak() {
        let s = runState(last: "2026-10-10")
        XCTAssertEqual(StreakEngine.status(StreakState(), today: "2026-10-10", calendar: cal), .fresh)
        XCTAssertEqual(StreakEngine.status(s, today: "2026-10-10", calendar: cal), .doneToday)
        XCTAssertEqual(StreakEngine.status(s, today: "2026-10-11", calendar: cal), .waiting)
        XCTAssertEqual(StreakEngine.status(s, today: "2026-10-13", calendar: cal), .protected)
        XCTAssertEqual(StreakEngine.status(s, today: "2026-10-15", calendar: cal), .broken)

        XCTAssertEqual(StreakEngine.displayStreak(s, today: "2026-10-13", calendar: cal), 5)
        XCTAssertEqual(StreakEngine.displayStreak(s, today: "2026-10-15", calendar: cal), 0)
    }

    func testRunIsBrokenWhenTheMonthsFreezesAreUsedUp() {
        let s = runState(last: "2026-10-10")
        let used = ["2026-10-02", "2026-10-03", "2026-10-04"]
        XCTAssertEqual(StreakEngine.status(s, today: "2026-10-12", excused: used, calendar: cal), .broken)
        XCTAssertEqual(StreakEngine.displayStreak(s, today: "2026-10-12", excused: used, calendar: cal), 0)
    }
}

final class FreezeRulesTests: XCTestCase {
    private let cal = testCalendar

    private func cover(_ s: StreakState, _ today: String, _ excused: [String] = []) -> [String]? {
        FreezeRules.coverableDays(s, today: today, excused: excused, calendar: cal)
    }

    func testMonthKeyAndAllowance() {
        XCTAssertEqual(FreezeRules.monthKey("2026-10-30"), "2026-10")
        XCTAssertEqual(FreezeRules.monthlyAllowance, 3)
        XCTAssertEqual(FreezeRules.left(inMonth: "2026-10", excused: []), 3)
        XCTAssertEqual(FreezeRules.left(inMonth: "2026-10", excused: ["2026-10-02", "2026-11-01"]), 2)
        XCTAssertEqual(FreezeRules.left(inMonth: "2026-10",
                                        excused: ["2026-10-02", "2026-10-03", "2026-10-04", "2026-10-05"]), 0)
    }

    func testNothingToCoverWhenNoDayWasMissed() {
        let s = runState(last: "2026-10-10")
        XCTAssertNil(cover(s, "2026-10-10"))
        XCTAssertNil(cover(s, "2026-10-11"))
    }

    func testCoversOneToThreeMissedDays() {
        let s = runState(last: "2026-10-10")
        XCTAssertEqual(cover(s, "2026-10-12"), ["2026-10-11"])
        XCTAssertEqual(cover(s, "2026-10-13"), ["2026-10-11", "2026-10-12"])
        XCTAssertEqual(cover(s, "2026-10-14"), ["2026-10-11", "2026-10-12", "2026-10-13"])
    }

    func testMoreThanThreeMissedDaysEndsTheRun() {
        let s = runState(last: "2026-10-10")
        XCTAssertNil(cover(s, "2026-10-15"))
    }

    func testNoRunMeansNothingToSave() {
        XCTAssertNil(cover(runState(current: 0, last: "2026-10-10"), "2026-10-12"))
        XCTAssertNil(cover(runState(last: nil), "2026-10-12"))
    }

    func testAllowanceRunsOut() {
        let s = runState(last: "2026-10-10")
        XCTAssertNil(cover(s, "2026-10-12", ["2026-10-02", "2026-10-03", "2026-10-04"]))

        // Two used, so one is left: one missed day is fine, two are not.
        let twoUsed = ["2026-10-02", "2026-10-03"]
        XCTAssertEqual(cover(s, "2026-10-12", twoUsed), ["2026-10-11"])
        XCTAssertNil(cover(s, "2026-10-13", twoUsed))
    }

    func testEachMissedDayCountsAgainstItsOwnMonth() {
        let s = runState(last: "2026-10-30")
        // Missed: 31 October and 1 November.
        XCTAssertEqual(cover(s, "2026-11-02"), ["2026-10-31", "2026-11-01"])
        // October's three are gone, so 31 October can't be covered even though November is untouched.
        XCTAssertNil(cover(s, "2026-11-02", ["2026-10-05", "2026-10-06", "2026-10-07"]))
        // Two of October's used leaves one for 31 October, and November has its own.
        XCTAssertEqual(cover(s, "2026-11-02", ["2026-10-05", "2026-10-06"]), ["2026-10-31", "2026-11-01"])
    }

    func testADayAlreadyCoveredCostsNothingMore() {
        let s = runState(last: "2026-10-10")
        let excused = ["2026-10-11", "2026-10-02", "2026-10-03"]   // October's three, one of them 11 Oct
        XCTAssertEqual(FreezeRules.left(inMonth: "2026-10", excused: excused), 0)
        XCTAssertEqual(cover(s, "2026-10-12", excused), ["2026-10-11"])
    }
}

// MARK: - Large numbers and scene helpers

final class LargeNumberTests: XCTestCase {
    func testAgreesWithFrenchNumberForZeroToOneHundred() {
        for n in 0...100 {
            XCTAssertEqual(LargeNumber.words(for: n), FrenchNumber.words(for: n), "n = \(n)")
        }
    }

    func testHundredsAndThePluralRule() {
        let expected: [Int: String] = [
            101: "cent un", 200: "deux cents", 201: "deux cent un", 280: "deux cent quatre-vingts"
        ]
        for (number, words) in expected {
            XCTAssertEqual(LargeNumber.words(for: number), words, "n = \(number)")
        }
    }

    func testThousandsNeverTakeAnS() {
        let expected: [Int: String] = [
            1000: "mille", 1001: "mille un", 2000: "deux mille",
            80_000: "quatre-vingt mille", 200_000: "deux cent mille"
        ]
        for (number, words) in expected {
            XCTAssertEqual(LargeNumber.words(for: number), words, "n = \(number)")
        }
    }

    func testYears() {
        XCTAssertEqual(LargeNumber.words(for: 1789), "mille sept cent quatre-vingt-neuf")
        XCTAssertEqual(LargeNumber.words(for: 1999), "mille neuf cent quatre-vingt-dix-neuf")
        XCTAssertEqual(LargeNumber.words(for: 2026), "deux mille vingt-six")
    }

    func testMillionsAndMilliards() {
        let expected: [Int: String] = [
            1_000_000: "un million",
            2_000_000: "deux millions",
            200_000_000: "deux cents millions",
            1_080_000: "un million quatre-vingt mille",
            2_000_080: "deux millions quatre-vingts",
            1_000_000_000: "un milliard",
            2_000_000_000: "deux milliards"
        ]
        for (number, words) in expected {
            XCTAssertEqual(LargeNumber.words(for: number), words, "n = \(number)")
        }
    }

    func testPhonePairs() {
        XCTAssertEqual(LargeNumber.pairWords(0), "zéro zéro")
        XCTAssertEqual(LargeNumber.pairWords(6), "zéro six")
        XCTAssertEqual(LargeNumber.pairWords(12), "douze")
        XCTAssertEqual(LargeNumber.pairWords(77), "soixante-dix-sept")
    }

    func testFeminineForHoursAndMinutes() {
        XCTAssertEqual(LargeNumber.feminine("un"), "une")
        XCTAssertEqual(LargeNumber.feminine("vingt et un"), "vingt et une")
        XCTAssertEqual(LargeNumber.feminine("quarante et un"), "quarante et une")
        XCTAssertEqual(LargeNumber.feminine("deux"), "deux")
        XCTAssertEqual(LargeNumber.feminine("soixante et onze"), "soixante et onze")
    }

    func testDatesAndMonths() {
        XCTAssertEqual(LargeNumber.dayWords(1), "premier")
        XCTAssertEqual(LargeNumber.dayWords(2), "deux")
        XCTAssertEqual(LargeNumber.dayWords(31), "trente et un")
        XCTAssertEqual(LargeNumber.months.count, 12)
        XCTAssertEqual(LargeNumber.months[1], "février")
        XCTAssertEqual(LargeNumber.months[7], "août")
        XCTAssertEqual(LargeNumber.months[11], "décembre")
    }
}

// MARK: - Saved data

/// A throwaway UserDefaults, so the tests never touch the real app data.
@MainActor
final class PersistenceTests: XCTestCase {
    private func freshDefaults() -> UserDefaults {
        let name = "FrancNumeroTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        addTeardownBlock { defaults.removePersistentDomain(forName: name) }
        return defaults
    }

    func testNothingSavedGivesAFreshProfileAndNoBackup() {
        let defaults = freshDefaults()
        let data = AppStore.load(from: defaults)
        XCTAssertFalse(data.hasOnboarded)
        XCTAssertNil(defaults.data(forKey: AppStore.unreadableKey))
    }

    func testSavedDataComesBackUnchanged() throws {
        let defaults = freshDefaults()
        var saved = AppData()
        saved.hasOnboarded = true
        saved.points = 420
        saved.completedDays = ["2026-11-27", "2026-11-28"]
        defaults.set(try JSONEncoder().encode(saved), forKey: AppStore.storageKey)

        XCTAssertEqual(AppStore.load(from: defaults), saved)
        XCTAssertNil(defaults.data(forKey: AppStore.unreadableKey))
    }

    func testUnreadableDataIsParkedNotLost() {
        let defaults = freshDefaults()
        let broken = Data("{\"points\": \"not a number\"}".utf8)
        defaults.set(broken, forKey: AppStore.storageKey)

        let loaded = AppStore.load(from: defaults)
        XCTAssertEqual(loaded.points, 0)
        XCTAssertEqual(defaults.data(forKey: AppStore.unreadableKey), broken)
    }

    func testAnEarlierBackupIsNeverOverwritten() {
        let defaults = freshDefaults()
        let first = Data("{\"points\": \"first\"}".utf8)
        let second = Data("{\"points\": \"second\"}".utf8)

        defaults.set(first, forKey: AppStore.storageKey)
        _ = AppStore.load(from: defaults)
        defaults.set(second, forKey: AppStore.storageKey)
        _ = AppStore.load(from: defaults)

        XCTAssertEqual(defaults.data(forKey: AppStore.unreadableKey), first)
    }
}
