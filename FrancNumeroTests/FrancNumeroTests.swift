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

// MARK: - Scenes: Au téléphone

/// A repeatable random generator, so generated rounds can be tested.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

final class PhoneSceneTests: XCTestCase {
    private func context(limit: Int, weight: @escaping (Int) -> Double = { _ in 1 }) -> SceneFactory.Context {
        SceneFactory.Context(limit: limit, weight: weight)
    }

    private func round(seed: UInt64, limit: Int = 99,
                       weight: @escaping (Int) -> Double = { _ in 1 }) -> [SceneItem] {
        var rng = SeededGenerator(seed: seed)
        return SceneFactory.items(kind: .phone, context: context(limit: limit, weight: weight), using: &rng)
    }

    func testARoundIsFiveNumbersOfFivePairs() {
        let items = round(seed: 1)
        XCTAssertEqual(items.count, 5)
        for item in items {
            XCTAssertEqual(item.answers.count, 5)
            XCTAssertTrue(item.answers.allSatisfy { $0.count == 2 })
            XCTAssertEqual(item.layout, .slots([2, 2, 2, 2, 2]))
            XCTAssertEqual(item.chunks.count, 5)
            XCTAssertEqual(item.numbers.count, 5)
        }
    }

    func testNumbersStartWithARealFrenchPrefix() {
        for seed in 1...20 {
            for item in round(seed: UInt64(seed)) {
                XCTAssertTrue(["01", "02", "03", "04", "05", "06", "07", "09"].contains(item.answers[0]),
                              item.answers[0])
            }
        }
    }

    func testPairsNeverGoAboveWhatTheLearnerHasUnlocked() {
        for seed in 1...30 {
            for item in round(seed: UInt64(seed), limit: 39) {
                for pair in item.answers.dropFirst() {
                    XCTAssertLessThanOrEqual(Int(pair) ?? 100, 39, pair)
                }
            }
        }
    }

    func testAPairNeverRepeatsWithinOneNumber() {
        for seed in 1...30 {
            for item in round(seed: UInt64(seed)) {
                XCTAssertEqual(Set(item.answers).count, 5)
            }
        }
    }

    func testTheSentenceSaysEveryPairInWords() {
        for item in round(seed: 7) {
            for chunk in item.chunks {
                XCTAssertTrue(item.spoken.contains(chunk.words), "\(chunk.words) in \(item.spoken)")
            }
            XCTAssertFalse(item.spoken.contains("{n}"))
        }
    }

    func testPairsAreSpokenTheFrenchWay() {
        let item = PhoneScene.item(frame: PhoneScene.frames[0], pairs: [6, 12, 34, 77, 98])
        XCTAssertEqual(item.answers, ["06", "12", "34", "77", "98"])
        XCTAssertEqual(item.chunks.map { $0.words },
                       ["zéro six", "douze", "trente-quatre", "soixante-dix-sept", "quatre-vingt-dix-huit"])
        XCTAssertEqual(item.numbers, [nil, 12, 34, 77, 98])
    }

    func testNumbersBelowTenAreNotRecordedAsMastery() {
        for item in round(seed: 3) {
            for (answer, number) in zip(item.answers, item.numbers) {
                let value = Int(answer) ?? 0
                XCTAssertEqual(number, value >= 10 ? value : nil)
            }
        }
    }

    func testTheSameSeedGivesTheSameRound() {
        XCTAssertEqual(round(seed: 42), round(seed: 42))
        XCTAssertNotEqual(round(seed: 42), round(seed: 43))
    }

    func testWeakNumbersComeUpMoreOften() {
        var withWeak = 0
        var withoutWeak = 0
        for seed in 1...40 {
            for item in round(seed: UInt64(seed), weight: { $0 == 77 ? 50 : 1 }) where item.answers.contains("77") {
                withWeak += 1
            }
            for item in round(seed: UInt64(seed)) where item.answers.contains("77") {
                withoutWeak += 1
            }
        }
        XCTAssertGreaterThan(withWeak, withoutWeak * 3)
    }
}

final class SceneRoundTests: XCTestCase {
    private func item(_ answers: [String]) -> SceneItem {
        let numbers: [Int?] = answers.map { (a: String) -> Int? in
            let n = Int(a) ?? 0
            return n >= 10 ? n : nil
        }
        return SceneItem(kind: .phone, context: "c", spoken: "s", answers: answers,
                         chunks: answers.map { SceneChunk(text: $0, words: $0) }, numbers: numbers,
                         layout: .slots(answers.map { $0.count }), parts: [])
    }

    private func typed(_ answers: [String]) -> PadState {
        var pad = PadState(lengths: answers.map { $0.count })
        for answer in answers {
            for character in answer {
                pad.digit(Int(String(character)) ?? 0)
            }
        }
        return pad
    }

    private let phone = ["06", "12", "34", "56", "78"]

    func testDigitsFillTheBoxesInOrder() {
        var pad = PadState(lengths: [2, 2])
        pad.digit(1); pad.digit(2); pad.digit(3)
        XCTAssertEqual(pad.entries, ["12", "3"])
        XCTAssertEqual(pad.activeSlot, 1)
        XCTAssertFalse(pad.isComplete)
        pad.digit(4)
        XCTAssertTrue(pad.isComplete)
        XCTAssertNil(pad.activeSlot)
        pad.digit(9)                                  // nothing left to fill
        XCTAssertEqual(pad.entries, ["12", "34"])
    }

    func testBackspaceStepsBackThroughTheBoxes() {
        var pad = PadState(lengths: [2, 2])
        pad.digit(1); pad.digit(2); pad.digit(3)
        pad.backspace()
        XCTAssertEqual(pad.entries, ["12", ""])
        pad.backspace()
        XCTAssertEqual(pad.entries, ["1", ""])
        pad.backspace(); pad.backspace()              // the second one has nothing to remove
        XCTAssertEqual(pad.entries, ["", ""])
    }

    func testAnEmptyPadIsNeverComplete() {
        XCTAssertFalse(PadState(lengths: []).isComplete)
    }

    func testAPerfectAnswerIsWorthFourMarks() {
        var round = SceneRound(kind: .phone, tier: 2, items: [item(phone)])
        let grade = round.submit(typed(phone))
        XCTAssertEqual(grade?.marks, 4)
        XCTAssertEqual(grade?.isCorrect, true)
        XCTAssertEqual(grade?.helped, false)
    }

    func testPartialCreditForFourPairsOfFive() {
        var round = SceneRound(kind: .phone, tier: 2, items: [item(phone)])
        var answer = phone
        answer[3] = "65"
        let grade = round.submit(typed(answer))
        XCTAssertEqual(grade?.slotOK, [true, true, true, false, true])
        XCTAssertEqual(grade?.marks, 3)
        XCTAssertEqual(grade?.isCorrect, false)
    }

    func testAWrongAnswerIsWorthNothing() {
        var round = SceneRound(kind: .phone, tier: 2, items: [item(phone)])
        let grade = round.submit(typed(["01", "01", "01", "01", "01"]))
        XCTAssertEqual(grade?.marks, 0)
    }

    func testEachPardonCostsAMarkAndThereAreTwo() {
        var round = SceneRound(kind: .phone, tier: 2, items: [item(phone)])
        XCTAssertTrue(round.askPardon())
        XCTAssertEqual(round.pardonsLeft, 1)
        XCTAssertTrue(round.askPardon())
        XCTAssertFalse(round.askPardon())
        let grade = round.submit(typed(phone))
        XCTAssertEqual(grade?.marks, 2)
        XCTAssertEqual(grade?.isCorrect, true)
        XCTAssertEqual(grade?.helped, true)
    }

    func testShowingTheWordsCapsTheItemAtOneMark() {
        var round = SceneRound(kind: .phone, tier: 2, items: [item(phone)])
        round.peek()
        XCTAssertEqual(round.submit(typed(phone))?.marks, 1)
    }

    func testTheThreeSpeedsGetFaster() {
        XCTAssertLessThan(SceneTier.rate(1), SceneTier.rate(2))
        XCTAssertLessThan(SceneTier.rate(2), SceneTier.rate(3))
    }

    func testPardonSaysItInPiecesSlowerThanAnyFirstListen() {
        var round = SceneRound(kind: .phone, tier: 3, items: [item(phone)])
        XCTAssertEqual(round.playback, .sentence(rate: SceneTier.rate(3)))

        _ = round.askPardon()
        XCTAssertEqual(round.playback, .parts(rate: SceneTier.Tuning.pardonRate,
                                              pause: SceneTier.Tuning.pardonPause))
        // Even the slowest first listen (Lent) is faster than the first Pardon.
        XCTAssertLessThan(SceneTier.Tuning.pardonRate, SceneTier.rate(1))

        _ = round.askPardon()
        XCTAssertEqual(round.playback, .parts(rate: SceneTier.Tuning.lastPardonRate,
                                              pause: SceneTier.Tuning.lastPardonPause))
        XCTAssertLessThan(SceneTier.Tuning.lastPardonRate, SceneTier.Tuning.pardonRate)
        XCTAssertGreaterThan(SceneTier.Tuning.lastPardonPause, SceneTier.Tuning.pardonPause)
    }

    func testPlaybackGoesBackToNormalOnTheNextItem() {
        var round = SceneRound(kind: .phone, tier: 2, items: [item(phone), item(phone)])
        _ = round.askPardon()
        _ = round.submit(typed(phone))
        round.next()
        XCTAssertEqual(round.playback, .sentence(rate: SceneTier.rate(2)))
    }

    func testReadingAlongCostsNoMarksButCountsAsHelped() {
        var along = SceneRound(kind: .phone, tier: 1, items: [item(phone)], readAlong: true)
        let grade = along.submit(typed(phone))
        XCTAssertEqual(grade?.marks, 4)
        XCTAssertEqual(grade?.helped, true)

        var alone = SceneRound(kind: .phone, tier: 1, items: [item(phone)])
        XCTAssertEqual(alone.submit(typed(phone))?.helped, false)
    }

    func testYouCannotMoveOnBeforeAnswering() {
        var round = SceneRound(kind: .phone, tier: 1, items: [item(phone), item(phone)])
        round.next()
        XCTAssertEqual(round.index, 0)
        XCTAssertNil(round.submit(PadState(lengths: [2, 2, 2, 2, 2])))   // incomplete pad
        XCTAssertNotNil(round.submit(typed(phone)))
        XCTAssertNil(round.submit(typed(phone)))                         // already answered
        round.next()
        XCTAssertEqual(round.index, 1)
        XCTAssertEqual(round.pardonsUsed, 0)
        XCTAssertFalse(round.peeked)
    }

    func testAPerfectRoundIsTwentyOutOfTwenty() {
        var round = SceneRound(kind: .phone, tier: 1, items: Array(repeating: item(phone), count: 5))
        while !round.isFinished {
            _ = round.submit(typed(phone))
            round.next()
        }
        XCTAssertEqual(round.grade, 20)
        XCTAssertTrue(round.passed)
    }

    func testPassMarkIsFifteen() {
        func play(marksPerItem pardons: Int) -> SceneRound {
            var round = SceneRound(kind: .phone, tier: 1, items: Array(repeating: item(phone), count: 5))
            while !round.isFinished {
                for _ in 0..<pardons { _ = round.askPardon() }
                _ = round.submit(typed(phone))
                round.next()
            }
            return round
        }
        let onePardonEach = play(marksPerItem: 1)     // 3 marks each: 15 of 20
        XCTAssertEqual(onePardonEach.grade, 15)
        XCTAssertTrue(onePardonEach.passed)
        let twoPardonsEach = play(marksPerItem: 2)    // 2 marks each: 10 of 20
        XCTAssertEqual(twoPardonsEach.grade, 10)
        XCTAssertFalse(twoPardonsEach.passed)
    }
}

final class SceneDataTests: XCTestCase {
    func testLentIsAlwaysOpen() {
        XCTAssertEqual(SceneData().unlockedTier(for: .phone), 1)
    }

    func testPassingASpeedOpensTheNext() {
        var data = SceneData()
        XCTAssertFalse(data.record(kind: .phone, tier: 1, grade: 14, day: "2026-11-28"))
        XCTAssertEqual(data.unlockedTier(for: .phone), 1)

        XCTAssertTrue(data.record(kind: .phone, tier: 1, grade: 15, day: "2026-11-28"))
        XCTAssertEqual(data.unlockedTier(for: .phone), 2)

        // Passing it again opens nothing new.
        XCTAssertFalse(data.record(kind: .phone, tier: 1, grade: 19, day: "2026-11-29"))

        XCTAssertTrue(data.record(kind: .phone, tier: 2, grade: 16, day: "2026-11-29"))
        XCTAssertEqual(data.unlockedTier(for: .phone), 3)

        // Rapide is the last speed, so there is nothing after it to open.
        XCTAssertFalse(data.record(kind: .phone, tier: 3, grade: 20, day: "2026-11-30"))
        XCTAssertEqual(data.unlockedTier(for: .phone), 3)
    }

    func testTheBestMarkIsKeptAndRoundsAreCounted() {
        var data = SceneData()
        _ = data.record(kind: .phone, tier: 1, grade: 18, day: "2026-11-28")
        _ = data.record(kind: .phone, tier: 1, grade: 9, day: "2026-11-29")
        let progress = data.progress[SceneKind.phone.rawValue]
        XCTAssertEqual(progress?.best, [18, 0, 0])
        XCTAssertEqual(progress?.rounds, 2)
        XCTAssertEqual(progress?.lastDay, "2026-11-29")
    }
}

@MainActor
final class SceneStoreTests: XCTestCase {
    private func freshDefaults() -> UserDefaults {
        let name = "FrancNumeroTests.scenes.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        addTeardownBlock { defaults.removePersistentDomain(forName: name) }
        return defaults
    }

    func testProgressSurvivesRelaunch() {
        let defaults = freshDefaults()
        let store = SceneStore(defaults: defaults)
        XCTAssertTrue(store.record(kind: .phone, tier: 1, grade: 17, day: "2026-11-28"))
        XCTAssertEqual(store.unlockedTier(for: .phone), 2)

        let reopened = SceneStore(defaults: defaults)
        XCTAssertEqual(reopened.unlockedTier(for: .phone), 2)
        XCTAssertEqual(reopened.progress(for: .phone).best, [17, 0, 0])
    }

    func testUnreadableSceneDataIsParkedNotLost() {
        let defaults = freshDefaults()
        let broken = Data("{\"progress\": 5}".utf8)
        defaults.set(broken, forKey: SceneStore.storageKey)

        let store = SceneStore(defaults: defaults)
        XCTAssertEqual(store.unlockedTier(for: .phone), 1)
        XCTAssertEqual(defaults.data(forKey: SceneStore.unreadableKey), broken)
    }
}

// MARK: - Scenes: À la caisse

final class PricePadTests: XCTestCase {
    func testEurosThenACommaThenTwoDigitsOfCentimes() {
        var pad = PadState(layout: .price(maxEuros: 2))
        XCTAssertFalse(pad.isComplete)
        pad.digit(1); pad.digit(2)
        XCTAssertTrue(pad.isComplete)                 // 12 with no comma means 12,00
        XCTAssertEqual(pad.values, ["12", "00"])
        XCTAssertTrue(pad.acceptsComma)

        pad.comma()
        XCTAssertFalse(pad.isComplete)                // after a comma the centimes are needed
        pad.digit(5)
        XCTAssertFalse(pad.isComplete)
        pad.digit(0)
        XCTAssertTrue(pad.isComplete)
        XCTAssertEqual(pad.values, ["12", "50"])

        pad.digit(9)                                  // a third centime digit is ignored
        XCTAssertEqual(pad.values, ["12", "50"])
    }

    func testEurosAreLimitedAndNeverStartWithZero() {
        var pad = PadState(layout: .price(maxEuros: 2))
        pad.digit(0)
        XCTAssertEqual(pad.entries[0], "")
        pad.digit(1); pad.digit(2); pad.digit(3)
        XCTAssertEqual(pad.entries[0], "12")

        var rent = PadState(layout: .price(maxEuros: 4))
        for d in [1, 2, 0, 0, 5] { rent.digit(d) }
        XCTAssertEqual(rent.entries[0], "1200")
    }

    func testTheCommaNeedsEurosFirstAndWorksOnce() {
        var pad = PadState(layout: .price(maxEuros: 2))
        pad.comma()
        XCTAssertFalse(pad.hasComma)
        pad.digit(5)
        pad.comma()
        XCTAssertTrue(pad.hasComma)
        XCTAssertFalse(pad.acceptsComma)
        pad.comma()
        XCTAssertTrue(pad.hasComma)
    }

    func testBackspaceRemovesCentimesThenTheCommaThenEuros() {
        var pad = PadState(layout: .price(maxEuros: 2))
        pad.digit(1); pad.digit(2); pad.comma(); pad.digit(5)
        pad.backspace()
        XCTAssertEqual(pad.entries, ["12", ""])
        XCTAssertTrue(pad.hasComma)
        pad.backspace()
        XCTAssertFalse(pad.hasComma)
        pad.backspace()
        XCTAssertEqual(pad.entries, ["1", ""])
        pad.backspace(); pad.backspace()
        XCTAssertEqual(pad.entries, ["", ""])
    }

    func testPhonePadsHaveNoComma() {
        var pad = PadState(lengths: [2, 2])
        pad.digit(1)
        XCTAssertFalse(pad.acceptsComma)
        pad.comma()
        XCTAssertFalse(pad.hasComma)
    }
}

final class PriceSceneTests: XCTestCase {
    private let plain = PriceScene.Frame(french: "{p}", context: "c", euros: 1...2000, hundreds: false)
    private let big = PriceScene.Frame(french: "{p}", context: "c", euros: 100...2000, hundreds: true)

    private func said(_ euros: Int, _ cents: Int) -> String {
        PriceScene.item(frame: plain, euros: euros, cents: cents).spoken
    }

    private func round(seed: UInt64, limit: Int) -> [SceneItem] {
        var rng = SeededGenerator(seed: seed)
        return SceneFactory.items(kind: .price, context: SceneFactory.Context(limit: limit), using: &rng)
    }

    func testPricesAreSpokenTheFrenchWay() {
        XCTAssertEqual(said(12, 50), "douze euros cinquante")
        XCTAssertEqual(said(1, 10), "un euro dix")
        XCTAssertEqual(said(2, 5), "deux euros cinq")
        XCTAssertEqual(said(21, 0), "vingt et un euros")
        XCTAssertEqual(said(80, 0), "quatre-vingts euros")
        XCTAssertEqual(said(5, 80), "cinq euros quatre-vingts")
        XCTAssertEqual(said(71, 99), "soixante et onze euros quatre-vingt-dix-neuf")
        XCTAssertEqual(said(200, 0), "deux cents euros")
        XCTAssertEqual(said(650, 0), "six cent cinquante euros")
        XCTAssertEqual(said(1200, 0), "mille deux cents euros")
    }

    func testAnItemCarriesItsAnswerChunksAndMasteryNumbers() {
        let item = PriceScene.item(frame: plain, euros: 12, cents: 50)
        XCTAssertEqual(item.answers, ["12", "50"])
        XCTAssertEqual(item.numbers, [12, 50])
        XCTAssertEqual(item.chunks.map { $0.words }, ["douze euros", "cinquante"])
        XCTAssertEqual(item.layout, .price(maxEuros: 2))

        let small = PriceScene.item(frame: plain, euros: 5, cents: 5)
        XCTAssertEqual(small.answers, ["5", "05"])
        XCTAssertEqual(small.numbers, [nil, nil])           // 0 to 9 are not tracked

        let rent = PriceScene.item(frame: big, euros: 650, cents: 0)
        XCTAssertEqual(rent.answers, ["650", "00"])
        XCTAssertEqual(rent.numbers, [nil, nil])
        XCTAssertEqual(rent.chunks.count, 1)                // no centimes to explain
        XCTAssertEqual(rent.layout, .price(maxEuros: 4))
    }

    func testARoundIsFiveDifferentSituations() {
        for limit in [19, 39, 99, 100] {
            for seed in 1...15 {
                let items = round(seed: UInt64(seed), limit: limit)
                XCTAssertEqual(items.count, 5, "limit \(limit)")
                XCTAssertEqual(Set(items.map { $0.context }).count, 5, "limit \(limit)")
            }
        }
    }

    func testPricesStayWithinWhatTheLearnerHasUnlocked() {
        for seed in 1...30 {
            for item in round(seed: UInt64(seed), limit: 39) {
                XCTAssertLessThanOrEqual(Int(item.answers[0]) ?? 1000, 39)
                XCTAssertLessThanOrEqual(Int(item.answers[1]) ?? 1000, 39)
            }
        }
    }

    func testNoHundredsUntilAllOfZeroToOneHundredIsUnlocked() {
        for seed in 1...30 {
            for item in round(seed: UInt64(seed), limit: 99) {
                XCTAssertLessThanOrEqual(Int(item.answers[0]) ?? 1000, 99)
            }
        }
    }

    func testEveryRoundHasOneRentOrFareOnceHundredsAreOpen() {
        for seed in 1...30 {
            let items = round(seed: UInt64(seed), limit: 100)
            let large = items.filter { (Int($0.answers[0]) ?? 0) >= 100 }
            XCTAssertEqual(large.count, 1)
            XCTAssertEqual(large.first?.answers[1], "00")
            XCTAssertEqual(large.first?.layout, .price(maxEuros: 4))
        }
    }

    func testCentimesAreRealisticAndSometimesAbsent() {
        var withCents = 0
        var without = 0
        for seed in 1...40 {
            for item in round(seed: UInt64(seed), limit: 99) {
                let cents = Int(item.answers[1]) ?? -1
                XCTAssertTrue(PriceScene.centsPool.contains(cents) || cents == 0, "\(cents)")
                if cents == 0 { without += 1 } else { withCents += 1 }
            }
        }
        XCTAssertGreaterThan(withCents, 0)
        XCTAssertGreaterThan(without, 0)
    }

    func testTheSameSeedGivesTheSameRound() {
        XCTAssertEqual(round(seed: 9, limit: 99), round(seed: 9, limit: 99))
    }
}

final class PriceGradingTests: XCTestCase {
    private let frame = PriceScene.Frame(french: "{p}", context: "c", euros: 1...99, hundreds: false)

    private func grade(_ euros: Int, _ cents: Int, typed: (inout PadState) -> Void) -> SceneGrade? {
        var round = SceneRound(kind: .price, tier: 2,
                               items: [PriceScene.item(frame: frame, euros: euros, cents: cents)])
        var pad = PadState(layout: .price(maxEuros: 2))
        typed(&pad)
        return round.submit(pad)
    }

    func testTheRightPriceIsFourMarks() {
        let result = grade(12, 50) { pad in
            pad.digit(1); pad.digit(2); pad.comma(); pad.digit(5); pad.digit(0)
        }
        XCTAssertEqual(result?.marks, 4)
        XCTAssertEqual(result?.isCorrect, true)
    }

    func testWholeEurosNeedNoComma() {
        let result = grade(12, 0) { pad in
            pad.digit(1); pad.digit(2)
        }
        XCTAssertEqual(result?.marks, 4)
    }

    func testWrongCentimesKeepTheEurosForHalfMarks() {
        let result = grade(12, 50) { pad in
            pad.digit(1); pad.digit(2); pad.comma(); pad.digit(0); pad.digit(5)
        }
        XCTAssertEqual(result?.slotOK, [true, false])
        XCTAssertEqual(result?.marks, 2)
    }

    func testForgettingTheCentimesIsWrong() {
        let result = grade(12, 50) { pad in
            pad.digit(1); pad.digit(2)
        }
        XCTAssertEqual(result?.slotOK, [true, false])
    }

    func testACommaWithoutCentimesCannotBeSubmitted() {
        let result = grade(12, 50) { pad in
            pad.digit(1); pad.digit(2); pad.comma()
        }
        XCTAssertNil(result)
    }
}

// MARK: - Saying a sentence in pieces, and reading along

final class SceneSpeechTests: XCTestCase {
    func testPhoneNumbersAreSplitIntoPairs() {
        let item = PhoneScene.item(frame: PhoneScene.frames[0], pairs: [6, 12, 34, 77, 98])
        XCTAssertEqual(item.parts, ["Alors, mon portable, c’est le", "zéro six", "douze",
                                    "trente-quatre", "soixante-dix-sept", "quatre-vingt-dix-huit"])
    }

    func testWhatFollowsTheNumberIsKeptWithoutItsFullStop() {
        let frame = PhoneScene.Frame(french: "Voilà, c’est le {n}. Vous avez bien noté ?", context: "c", mobile: true)
        let item = PhoneScene.item(frame: frame, pairs: [6, 12, 34, 56, 78])
        XCTAssertEqual(item.parts.last, "Vous avez bien noté ?")
        XCTAssertEqual(item.parts.first, "Voilà, c’est le")
    }

    func testAPunctuationOnlyEndingIsDropped() {
        let item = PhoneScene.item(frame: PhoneScene.frames[1], pairs: [6, 12, 34, 56, 78])   // "Notez bien : {n}."
        XCTAssertEqual(item.parts.first, "Notez bien :")
        XCTAssertEqual(item.parts.last, "soixante-dix-huit")
    }

    func testPricesAreSplitIntoEurosAndCentimes() {
        let frame = PriceScene.Frame(french: "Un café, c’est {p}.", context: "c", euros: 1...4, hundreds: false)
        XCTAssertEqual(PriceScene.item(frame: frame, euros: 3, cents: 50).parts,
                       ["Un café, c’est", "trois euros", "cinquante"])
        XCTAssertEqual(PriceScene.item(frame: frame, euros: 2, cents: 0).parts,
                       ["Un café, c’est", "deux euros"])
    }

    func testEveryGeneratedItemHasPartsThatSpellOutTheNumber() {
        var rng = SeededGenerator(seed: 5)
        let context = SceneFactory.Context(limit: 100)
        for kind in SceneKind.allCases {
            for item in SceneFactory.items(kind: kind, context: context, using: &rng) {
                XCTAssertGreaterThanOrEqual(item.parts.count, 2, item.spoken)
                for chunk in item.chunks {
                    XCTAssertTrue(item.parts.contains(chunk.words), "\(chunk.words) in \(item.parts)")
                }
            }
        }
    }

    func testReadAlongIsOnByDefaultAndRemembered() {
        XCTAssertTrue(SceneData().readAlong)

        let old = Data("{\"version\": 1, \"progress\": {}}".utf8)       // saved before read-along existed
        XCTAssertEqual(try? JSONDecoder().decode(SceneData.self, from: old).readAlong, true)
    }
}

@MainActor
final class SceneReadAlongStoreTests: XCTestCase {
    func testTheChoiceSurvivesRelaunch() {
        let name = "FrancNumeroTests.readalong.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        addTeardownBlock { defaults.removePersistentDomain(forName: name) }

        let store = SceneStore(defaults: defaults)
        XCTAssertTrue(store.data.readAlong)
        store.setReadAlong(false)
        XCTAssertFalse(SceneStore(defaults: defaults).data.readAlong)
    }
}

// MARK: - Scenes: L’heure

final class TimeSceneTests: XCTestCase {
    private let plain = TimeScene.Frame(french: "{t}", context: "c", hours: [15], minutes: .any)
    private let train = TimeScene.Frame(french: "Le train part à {t}.", context: "c", hours: [15], minutes: .any)

    private func said(_ hour: Int, _ minute: Int) -> String {
        TimeScene.item(frame: plain, hour: hour, minute: minute).spoken
    }

    private func round(seed: UInt64, limit: Int) -> [SceneItem] {
        var rng = SeededGenerator(seed: seed)
        return SceneFactory.items(kind: .time, context: SceneFactory.Context(limit: limit), using: &rng)
    }

    func testTimesAreSpokenOnTheTwentyFourHourClock() {
        XCTAssertEqual(said(15, 35), "quinze heures trente-cinq")
        XCTAssertEqual(said(8, 0), "huit heures")
        XCTAssertEqual(said(9, 5), "neuf heures cinq")
        XCTAssertEqual(said(17, 45), "dix-sept heures quarante-cinq")
        XCTAssertEqual(said(20, 0), "vingt heures")
        XCTAssertEqual(said(22, 50), "vingt-deux heures cinquante")
        XCTAssertEqual(said(23, 59), "vingt-trois heures cinquante-neuf")
    }

    func testHeuresAndMinutesAreFeminine() {
        XCTAssertEqual(said(1, 0), "une heure")
        XCTAssertEqual(said(1, 1), "une heure une")
        XCTAssertEqual(said(21, 0), "vingt et une heures")
        XCTAssertEqual(said(21, 21), "vingt et une heures vingt et une")
        XCTAssertEqual(said(2, 31), "deux heures trente et une")
    }

    func testMidnightIsZeroHeure() {
        XCTAssertEqual(said(0, 0), "zéro heure")
        XCTAssertEqual(said(0, 15), "zéro heure quinze")
    }

    func testAnItemCarriesItsAnswerChunksPartsAndMasteryNumbers() {
        let item = TimeScene.item(frame: train, hour: 15, minute: 35)
        XCTAssertEqual(item.answers, ["15", "35"])
        XCTAssertEqual(item.numbers, [15, 35])
        XCTAssertEqual(item.chunks.map { $0.words }, ["quinze heures", "trente-cinq"])
        XCTAssertEqual(item.layout, .slots([2, 2]))
        XCTAssertEqual(item.parts, ["Le train part à", "quinze heures", "trente-cinq"])

        let early = TimeScene.item(frame: train, hour: 8, minute: 0)
        XCTAssertEqual(early.answers, ["08", "00"])
        XCTAssertEqual(early.numbers, [nil, nil])
        XCTAssertEqual(early.chunks.count, 1)             // no minutes to explain
        XCTAssertEqual(early.parts, ["Le train part à", "huit heures"])
    }

    func testARoundIsFiveDifferentSituations() {
        for limit in [19, 39, 59, 100] {
            for seed in 1...15 {
                let items = round(seed: UInt64(seed), limit: limit)
                XCTAssertEqual(items.count, 5, "limit \(limit)")
                XCTAssertEqual(Set(items.map { $0.context }).count, 5, "limit \(limit)")
            }
        }
    }

    func testTimesAreRealAndStayWithinWhatIsUnlocked() {
        for limit in [19, 39, 100] {
            for seed in 1...30 {
                for item in round(seed: UInt64(seed), limit: limit) {
                    let hour = Int(item.answers[0]) ?? 99
                    let minute = Int(item.answers[1]) ?? 99
                    XCTAssertLessThanOrEqual(hour, min(23, limit), "hour at limit \(limit)")
                    XCTAssertLessThanOrEqual(minute, min(59, limit), "minute at limit \(limit)")
                }
            }
        }
    }

    func testShopsAndRestaurantsUseQuarterHours() {
        var seen = 0
        for seed in 1...60 {
            for item in round(seed: UInt64(seed), limit: 100)
            where item.context == "A shop assistant tells you when the shop opens."
                || item.context == "The waiter tells you when the restaurant closes." {
                seen += 1
                XCTAssertTrue(["00", "15", "30", "45"].contains(item.answers[1]), item.answers[1])
            }
        }
        XCTAssertGreaterThan(seen, 0)
    }

    func testMasteryNumbersFollowTheAnswers() {
        for item in round(seed: 4, limit: 100) {
            let hour = Int(item.answers[0]) ?? 0
            let minute = Int(item.answers[1]) ?? 0
            XCTAssertEqual(item.numbers, [hour >= 10 ? hour : nil, minute >= 10 ? minute : nil])
        }
    }

    func testTheClockIsOneOfTheScenes() {
        XCTAssertEqual(SceneKind.allCases.count, 4)
        XCTAssertTrue(SceneKind.allCases.contains(.date))
        XCTAssertTrue(SceneKind.allCases.contains(.time))
    }

    func testGradingHourAndMinutes() {
        func play(_ digits: [Int]) -> SceneGrade? {
            var round = SceneRound(kind: .time, tier: 2, items: [TimeScene.item(frame: train, hour: 15, minute: 35)])
            var pad = PadState(lengths: [2, 2])
            for d in digits { pad.digit(d) }
            return round.submit(pad)
        }
        XCTAssertEqual(play([1, 5, 3, 5])?.marks, 4)
        let wrongMinute = play([1, 5, 3, 6])
        XCTAssertEqual(wrongMinute?.slotOK, [true, false])
        XCTAssertEqual(wrongMinute?.marks, 2)
        XCTAssertEqual(play([3, 5, 1, 5])?.marks, 0)              // hour and minutes swapped
    }
}

// MARK: - The daily quest

final class QuestPlannerTests: XCTestCase {
    private let cal = testCalendar
    private let everything = QuestContext(scenesOpen: true, voiceAvailable: true, shakiest: [16, 71, 97])
    private let basicOnly = QuestContext(scenesOpen: false, voiceAvailable: false, shakiest: [])

    /// The quests for a run of days, each avoiding the one before it, as the app will do.
    private func quests(_ context: QuestContext, days: Int, from start: String = "2026-12-01") -> [QuestRecord] {
        var result: [QuestRecord] = []
        var day = start
        var previous: QuestKind?
        for _ in 0..<days {
            let quest = QuestPlanner.makeQuest(day: day, context: context, avoiding: previous)
            result.append(quest)
            previous = quest.kind
            day = DayKey.adding(1, to: day, calendar: cal)
        }
        return result
    }

    func testTheHashIsTheSameOnEveryLaunch() {
        XCTAssertEqual(QuestPlanner.stableHash("2026-12-08"), 1_755_028_692_368_672_052)
        XCTAssertNotEqual(QuestPlanner.stableHash("2026-12-08"), QuestPlanner.stableHash("2026-12-09"))
    }

    func testOnlyBasicQuestsWhenNothingElseIsOpen() {
        XCTAssertEqual(Set(QuestPlanner.eligible(basicOnly)), [.cleanPage, .highMark, .twoPages])
    }

    func testScenesAddSceneQuests() {
        let scenes = QuestContext(scenesOpen: true, voiceAvailable: false, shakiest: [])
        XCTAssertEqual(Set(QuestPlanner.eligible(scenes)),
                       [.cleanPage, .highMark, .twoPages, .sceneRound, .sceneHighMark])
    }

    func testListeningAndNoPardonNeedAFrenchVoice() {
        let voice = QuestContext(scenesOpen: false, voiceAvailable: true, shakiest: [])
        XCTAssertEqual(Set(QuestPlanner.eligible(voice)), [.cleanPage, .highMark, .twoPages, .listening])
        XCTAssertTrue(QuestPlanner.eligible(everything).contains(.sceneNoPardon))
        XCTAssertFalse(QuestPlanner.eligible(QuestContext(scenesOpen: true, voiceAvailable: false, shakiest: []))
            .contains(.sceneNoPardon))
    }

    func testWeakNumbersNeedThreeShakyNumbers() {
        XCTAssertFalse(QuestPlanner.eligible(QuestContext(scenesOpen: false, voiceAvailable: false, shakiest: [16, 71]))
            .contains(.weakNumbers))
        XCTAssertTrue(QuestPlanner.eligible(QuestContext(scenesOpen: false, voiceAvailable: false, shakiest: [16, 71, 97]))
            .contains(.weakNumbers))
    }

    func testTheSameDayAlwaysGivesTheSameQuest() {
        let a = QuestPlanner.makeQuest(day: "2026-12-08", context: everything, avoiding: .cleanPage)
        let b = QuestPlanner.makeQuest(day: "2026-12-08", context: everything, avoiding: .cleanPage)
        XCTAssertEqual(a, b)
    }

    func testNeverTheSameKindTwiceRunning() {
        for context in [everything, basicOnly] {
            let run = quests(context, days: 120)
            for (yesterday, today) in zip(run, run.dropFirst()) {
                XCTAssertNotEqual(yesterday.kind, today.kind, today.day)
            }
        }
    }

    func testEveryKindComesUpOverThreeMonths() {
        XCTAssertEqual(Set(quests(everything, days: 90).map { $0.kind }), Set(QuestKind.allCases))
        XCTAssertEqual(Set(quests(basicOnly, days: 90).map { $0.kind }), [.cleanPage, .highMark, .twoPages])
    }

    func testEachKindHasItsTargetAndTask() {
        var firstOfEach: [QuestKind: QuestRecord] = [:]
        for quest in quests(everything, days: 90) where firstOfEach[quest.kind] == nil {
            firstOfEach[quest.kind] = quest
        }
        let targets: [QuestKind: Int] = [
            .cleanPage: 1, .highMark: 1, .twoPages: 2, .weakNumbers: 3,
            .listening: 10, .sceneRound: 1, .sceneHighMark: 1, .sceneNoPardon: 1
        ]
        for (kind, target) in targets {
            XCTAssertEqual(firstOfEach[kind]?.target, target, "\(kind)")
            XCTAssertFalse(firstOfEach[kind]?.task.isEmpty ?? true, "\(kind)")
        }
        XCTAssertEqual(firstOfEach[.weakNumbers]?.numbers, [16, 71, 97])
        XCTAssertEqual(firstOfEach[.weakNumbers]?.task, "Get these numbers right first try: 16, 71, 97.")
    }

    func testTheShakiestNumbersAreTheOnesSeenButNotSolid() {
        var records = Array(repeating: MasteryRecord(), count: 101)
        records[16].seen = 4; records[16].box = 0; records[16].misses = 3
        records[71].seen = 3; records[71].box = 0; records[71].misses = 1
        records[97].seen = 2; records[97].box = 1
        records[15].seen = 5; records[15].box = 4       // solid: not a candidate
        // 20 is unseen: not a candidate

        let all = Array(0...100)
        XCTAssertEqual(QuestPlanner.shakiest(records: records, unlocked: all), [16, 71, 97])
        XCTAssertEqual(QuestPlanner.shakiest(records: records, unlocked: all, count: 2), [16, 71])
        XCTAssertEqual(QuestPlanner.shakiest(records: records, unlocked: Array(0...50)), [16])
        XCTAssertEqual(QuestPlanner.shakiest(records: Array(repeating: MasteryRecord(), count: 101), unlocked: all), [])
    }
}

final class QuestRulesTests: XCTestCase {
    private func record(_ kind: QuestKind, target: Int = 1, numbers: [Int] = []) -> QuestRecord {
        QuestRecord(day: "2026-12-08", kind: kind, target: target, numbers: numbers)
    }

    private func run(_ events: [QuestEvent], on start: QuestRecord) -> QuestRecord {
        events.reduce(start) { QuestRules.apply($1, to: $0) }
    }

    func testACleanPageNeedsNoRatures() {
        let start = record(.cleanPage)
        XCTAssertFalse(QuestRules.apply(.page(grade: 18, ratures: 1), to: start).isDone)
        XCTAssertTrue(QuestRules.apply(.page(grade: 12, ratures: 0), to: start).isDone)
    }

    func testAHighMarkNeedsSixteen() {
        let start = record(.highMark)
        XCTAssertFalse(QuestRules.apply(.page(grade: 15, ratures: 0), to: start).isDone)
        XCTAssertTrue(QuestRules.apply(.page(grade: 16, ratures: 2), to: start).isDone)
        XCTAssertTrue(QuestRules.apply(.page(grade: 20, ratures: 0), to: start).isDone)
    }

    func testTwoPagesNeedsTwoPages() {
        var quest = record(.twoPages, target: 2)
        quest = QuestRules.apply(.page(grade: 3, ratures: 2), to: quest)
        XCTAssertEqual(quest.progress, 1)
        XCTAssertFalse(quest.isDone)
        quest = QuestRules.apply(.page(grade: 3, ratures: 2), to: quest)
        XCTAssertTrue(quest.isDone)
        quest = QuestRules.apply(.page(grade: 3, ratures: 2), to: quest)
        XCTAssertEqual(quest.progress, 2)
    }

    func testWeakNumbersCountOnlyFirstTryRightAnswersOnTheTargets() {
        var quest = record(.weakNumbers, target: 3, numbers: [16, 71, 97])
        quest = QuestRules.apply(.answer(number: 16, kind: .read, outcome: .first), to: quest)
        XCTAssertEqual(quest.progress, 1)
        quest = QuestRules.apply(.answer(number: 16, kind: .listen, outcome: .first), to: quest)   // already got it
        XCTAssertEqual(quest.progress, 1)
        quest = QuestRules.apply(.answer(number: 71, kind: .read, outcome: .second), to: quest)    // not first try
        quest = QuestRules.apply(.answer(number: 71, kind: .read, outcome: .failed), to: quest)
        quest = QuestRules.apply(.answer(number: 5, kind: .read, outcome: .first), to: quest)      // not a target
        quest = QuestRules.apply(.answer(number: 97, kind: .intro, outcome: .first), to: quest)    // a teaching card
        XCTAssertEqual(quest.progress, 1)
        quest = QuestRules.apply(.answer(number: 71, kind: .listen, outcome: .first), to: quest)
        quest = QuestRules.apply(.answer(number: 97, kind: .dictation, outcome: .first), to: quest)
        XCTAssertTrue(quest.isDone)
        XCTAssertEqual(quest.hit.sorted(), [16, 71, 97])
    }

    func testListeningCountsCorrectAnswersToWhatYouHear() {
        var quest = record(.listening, target: 10)
        quest = QuestRules.apply(.answer(number: 5, kind: .read, outcome: .first), to: quest)        // you see it
        quest = QuestRules.apply(.answer(number: 5, kind: .decode, outcome: .first), to: quest)      // you see it
        quest = QuestRules.apply(.answer(number: 5, kind: .transcribe, outcome: .failed), to: quest) // wrong
        XCTAssertEqual(quest.progress, 0)
        quest = QuestRules.apply(.answer(number: 5, kind: .listen, outcome: .first), to: quest)
        quest = QuestRules.apply(.answer(number: 6, kind: .dictation, outcome: .second), to: quest)
        quest = QuestRules.apply(.answer(number: 7, kind: .transcribe, outcome: .first), to: quest)
        XCTAssertEqual(quest.progress, 3)

        let almost = run(Array(repeating: .answer(number: 9, kind: .dictation, outcome: .first), count: 14), on: record(.listening, target: 10))
        XCTAssertTrue(almost.isDone)
        XCTAssertEqual(almost.progress, 10)             // never more than the target
    }

    func testSceneQuests() {
        XCTAssertTrue(QuestRules.apply(.sceneRound(grade: 4, pardons: 5, peeked: true), to: record(.sceneRound)).isDone)

        let high = record(.sceneHighMark)
        XCTAssertFalse(QuestRules.apply(.sceneRound(grade: 14, pardons: 0, peeked: false), to: high).isDone)
        XCTAssertTrue(QuestRules.apply(.sceneRound(grade: 15, pardons: 4, peeked: false), to: high).isDone)

        let calm = record(.sceneNoPardon)
        XCTAssertFalse(QuestRules.apply(.sceneRound(grade: 20, pardons: 1, peeked: false), to: calm).isDone)
        XCTAssertFalse(QuestRules.apply(.sceneRound(grade: 20, pardons: 0, peeked: true), to: calm).isDone)
        XCTAssertTrue(QuestRules.apply(.sceneRound(grade: 5, pardons: 0, peeked: false), to: calm).isDone)
    }

    func testEventsOfTheWrongKindAreIgnored() {
        XCTAssertEqual(QuestRules.apply(.sceneRound(grade: 20, pardons: 0, peeked: false), to: record(.cleanPage)).progress, 0)
        XCTAssertEqual(QuestRules.apply(.page(grade: 20, ratures: 0), to: record(.sceneRound)).progress, 0)
        XCTAssertEqual(QuestRules.apply(.answer(number: 5, kind: .listen, outcome: .first), to: record(.highMark)).progress, 0)
    }

    func testAFinishedQuestDoesNotChange() {
        let done = QuestRules.apply(.page(grade: 20, ratures: 0), to: record(.highMark))
        XCTAssertTrue(done.isDone)
        XCTAssertEqual(QuestRules.apply(.page(grade: 1, ratures: 5), to: done), done)
    }

    func testTheRewardIsThirtyPoints() {
        XCTAssertEqual(QuestRules.rewardPoints, 30)
    }
}

final class QuestRecordTests: XCTestCase {
    func testASavedQuestComesBackUnchanged() throws {
        var quest = QuestRecord(day: "2026-12-08", kind: .weakNumbers, target: 3, numbers: [16, 71, 97])
        quest = QuestRules.apply(.answer(number: 71, kind: .read, outcome: .first), to: quest)
        quest.rewarded = false
        let data = try JSONEncoder().encode(quest)
        XCTAssertEqual(try JSONDecoder().decode(QuestRecord.self, from: data), quest)
    }

    func testAMinimalSavedQuestStillLoads() throws {
        let json = Data("{\"day\":\"2026-12-08\",\"kind\":\"twoPages\",\"target\":2}".utf8)
        let quest = try JSONDecoder().decode(QuestRecord.self, from: json)
        XCTAssertEqual(quest.progress, 0)
        XCTAssertEqual(quest.numbers, [])
        XCTAssertFalse(quest.rewarded)
        XCTAssertFalse(quest.isDone)
    }
}

// MARK: - The quest log and saving it

final class QuestLogTests: XCTestCase {
    private let everything = QuestContext(scenesOpen: true, voiceAvailable: true, shakiest: [16, 71, 97])

    private func old(_ day: String, _ kind: QuestKind = .cleanPage) -> QuestRecord {
        QuestRecord(day: day, kind: kind, target: 1)
    }

    func testTodaysQuestIsAddedOnce() {
        let once = QuestLog.ensuring([], day: "2026-12-08", yesterday: "2026-12-07", context: everything)
        XCTAssertEqual(once.count, 1)
        XCTAssertEqual(once.last?.day, "2026-12-08")
        let twice = QuestLog.ensuring(once, day: "2026-12-08", yesterday: "2026-12-07", context: everything)
        XCTAssertEqual(twice, once)
    }

    func testTheContextIsOnlyWorkedOutWhenAQuestIsNeeded() {
        var calls = 0
        func context() -> QuestContext { calls += 1; return everything }
        let log = QuestLog.ensuring([], day: "2026-12-08", yesterday: "2026-12-07", context: context())
        XCTAssertEqual(calls, 1)
        _ = QuestLog.ensuring(log, day: "2026-12-08", yesterday: "2026-12-07", context: context())
        XCTAssertEqual(calls, 1)
    }

    func testTodayAvoidsYesterdaysKind() {
        let plain = QuestPlanner.kind(for: "2026-12-08", context: everything, avoiding: nil)
        let log = QuestLog.ensuring([old("2026-12-07", plain)], day: "2026-12-08", yesterday: "2026-12-07", context: everything)
        XCTAssertNotEqual(log.last?.kind, plain)
    }

    func testOnlyTheLastHundredAndTwentyQuestsAreKept() {
        var log: [QuestRecord] = []
        var day = "2026-01-01"
        for _ in 0..<130 {
            log.append(old(day))
            day = DayKey.adding(1, to: day, calendar: testCalendar)
        }
        let next = QuestLog.ensuring(log, day: "2027-06-01", yesterday: "2027-05-31", context: everything)
        XCTAssertEqual(next.count, QuestLog.limit)
        XCTAssertEqual(next.last?.day, "2027-06-01")
    }

    func testTheRewardIsPaidOnlyOnce() {
        let log = [old("2026-12-08", .highMark)]
        let first = QuestLog.applying(.page(grade: 17, ratures: 0), to: log, day: "2026-12-08")
        XCTAssertEqual(first.paid, QuestRules.rewardPoints)
        XCTAssertEqual(first.log.last?.rewarded, true)
        let again = QuestLog.applying(.page(grade: 20, ratures: 0), to: first.log, day: "2026-12-08")
        XCTAssertEqual(again.paid, 0)
        XCTAssertEqual(again.log, first.log)
    }

    func testAnEventThatChangesNothingPaysNothing() {
        let log = [old("2026-12-08", .highMark)]
        let result = QuestLog.applying(.page(grade: 10, ratures: 0), to: log, day: "2026-12-08")
        XCTAssertEqual(result.paid, 0)
        XCTAssertEqual(result.log, log)
    }

    func testOnlyTodaysQuestMoves() {
        let log = [old("2026-12-07", .cleanPage), old("2026-12-08", .cleanPage)]
        let result = QuestLog.applying(.page(grade: 10, ratures: 0), to: log, day: "2026-12-08")
        XCTAssertEqual(result.log.first?.progress, 0)
        XCTAssertEqual(result.log.last?.isDone, true)
    }

    func testNothingHappensWhenThereIsNoQuestForToday() {
        let log = [old("2026-12-07")]
        let result = QuestLog.applying(.page(grade: 20, ratures: 0), to: log, day: "2026-12-08")
        XCTAssertEqual(result.log, log)
        XCTAssertEqual(result.paid, 0)
    }
}

final class QuestSavingTests: XCTestCase {
    func testAProfileSavedBeforeQuestsStillLoads() throws {
        let json = Data("{\"version\":1,\"points\":50}".utf8)
        let data = try JSONDecoder().decode(AppData.self, from: json)
        XCTAssertEqual(data.points, 50)
        XCTAssertEqual(data.quests, [])
    }

    func testAnUnreadableQuestLogNeverWipesTheProfile() throws {
        let json = Data("{\"version\":1,\"points\":50,\"quests\":5}".utf8)
        let data = try JSONDecoder().decode(AppData.self, from: json)
        XCTAssertEqual(data.points, 50)
        XCTAssertEqual(data.quests, [])
    }

    func testTheQuestLogSurvivesSaving() throws {
        var data = AppData()
        data.points = 120
        data.quests = [QuestRecord(day: "2026-12-08", kind: .weakNumbers, target: 3, numbers: [16, 71, 97])]
        let saved = try JSONEncoder().encode(data)
        XCTAssertEqual(try JSONDecoder().decode(AppData.self, from: saved), data)
    }

    func testARoundRemembersPardonsAndPeeksAcrossItems() {
        func item() -> SceneItem {
            SceneItem(kind: .phone, context: "c", spoken: "s", answers: ["06", "12"],
                      chunks: [], numbers: [nil, 12], layout: .slots([2, 2]), parts: [])
        }
        func typed() -> PadState {
            var pad = PadState(lengths: [2, 2])
            [0, 6, 1, 2].forEach { pad.digit($0) }
            return pad
        }
        var round = SceneRound(kind: .phone, tier: 1, items: [item(), item()])
        XCTAssertEqual(round.totalPardons, 0)
        XCTAssertFalse(round.anyPeek)

        _ = round.askPardon()
        _ = round.submit(typed())
        round.next()
        _ = round.askPardon()
        _ = round.askPardon()
        round.peek()
        XCTAssertEqual(round.totalPardons, 3)
        XCTAssertTrue(round.anyPeek)
        XCTAssertEqual(round.pardonsUsed, 2)           // this item only
    }

    func testARewardStartsWithNoQuestBonus() {
        XCTAssertEqual(SceneReward(grade: 15, points: 75, isDaily: true, streak: 3).questReward, 0)
    }
}

// MARK: - The quest on screen

final class QuestDisplayTests: XCTestCase {
    func testWhichQuestsSendYouToTheScenes() {
        let scenes: Set<QuestKind> = [.sceneRound, .sceneHighMark, .sceneNoPardon]
        for kind in QuestKind.allCases {
            XCTAssertEqual(kind.usesScenes, scenes.contains(kind), "\(kind)")
        }
    }

    func testHowFarAlongAQuestIs() {
        var quest = QuestRecord(day: "2026-12-08", kind: .listening, target: 10)
        XCTAssertEqual(quest.fraction, 0)
        quest.progress = 4
        XCTAssertEqual(quest.fraction, 0.4, accuracy: 0.0001)
        quest.progress = 10
        XCTAssertEqual(quest.fraction, 1)
        XCTAssertEqual(QuestRecord(day: "2026-12-08", kind: .weakNumbers, target: 0).fraction, 0)
    }
}

// MARK: - Teacher's remarks

final class RemarkTests: XCTestCase {
    func testTheEnglishLineNeverJustRepeatsTheFrench() {
        let letters = { (text: String) -> String in text.lowercased().filter { $0.isLetter } }
        for grade in 0...20 {
            let remark = Remark.forGrade(grade)
            XCTAssertNotEqual(letters(remark.french), letters(remark.english), "grade \(grade)")
        }
    }
}

final class QuestPageTests: XCTestCase {
    func testPendingNumbersShrinkAsTheyAreHit() {
        var quest = QuestRecord(day: "2026-12-15", kind: .weakNumbers, target: 3, numbers: [3, 5, 7])
        quest.hit = [5]
        XCTAssertEqual(quest.pendingNumbers, [3, 7])
        quest.progress = 3
        XCTAssertEqual(quest.pendingNumbers, [])
        let other = QuestRecord(day: "2026-12-15", kind: .twoPages, target: 2)
        XCTAssertEqual(other.pendingNumbers, [])
    }

    func testForcedQuestNumbersMakeThePageEvenWhenNotDue() {
        var records = Array(repeating: MasteryRecord(), count: 101)
        for n in 0...19 {
            records[n].seen = 1
            records[n].box = 1
            records[n].due = "2026-12-15"
        }
        // Not due, and stronger than everything else, so the page would not normally need them.
        for n in [3, 5, 7] {
            records[n].box = 2
            records[n].due = "2026-12-20"
        }
        var rng = SystemRandomNumberGenerator()
        let page = SessionBuilder.build(pool: Array(0...19), records: records, today: "2026-12-15",
                                        forced: [3, 5, 7], audioAvailable: true, using: &rng)
        let tested = Set(page.filter { !$0.kind.isCard }.map { $0.number })
        XCTAssertTrue(tested.isSuperset(of: [3, 5, 7]))
    }
}

final class SceneResetTests: XCTestCase {
    @MainActor
    func testResetClearsSceneProgressForGood() {
        let name = "FrancNumeroTests.reset.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        addTeardownBlock { defaults.removePersistentDomain(forName: name) }
        let store = SceneStore(defaults: defaults)
        store.record(kind: .phone, tier: 1, grade: 18, day: "2026-12-15")
        store.reset()
        XCTAssertEqual(store.unlockedTier(for: .phone), 1)
        XCTAssertEqual(SceneStore(defaults: defaults).progress(for: .phone).best, [0, 0, 0])
    }
}

final class UpcomingQuestTests: XCTestCase {
    private let context = QuestContext(scenesOpen: true, voiceAvailable: true, shakiest: [3, 5, 7])

    func testUpcomingMatchesWhatTheAppWouldPickLater() {
        let today = "2026-12-15"
        let log = QuestLog.ensuring([], day: today, yesterday: "2026-12-14", context: context)
        let list = QuestLog.upcoming(log, from: today, days: 14, context: context)
        XCTAssertEqual(list.count, 14)
        XCTAssertEqual(list[0], log[0])
        // Opening the app for the first time on a later day must give the same quest.
        for quest in list.dropFirst() {
            let later = QuestLog.ensuring(log, day: quest.day,
                                          yesterday: DayKey.adding(-1, to: quest.day), context: context)
            XCTAssertEqual(later.last, quest)
        }
    }

    func testSnapshotQuestsAreOptionalAndFoundByDay() throws {
        var snapshot = WidgetSnapshot()
        let old = try JSONDecoder().decode(WidgetSnapshot.self, from: JSONEncoder().encode(snapshot))
        XCTAssertNil(old.quests)
        snapshot.quests = [WidgetSnapshot.DayQuest(day: "2026-12-15", text: "two pages today", done: false)]
        XCTAssertEqual(snapshot.quest(on: "2026-12-15")?.text, "two pages today")
        XCTAssertNil(snapshot.quest(on: "2026-12-16"))
    }
}

final class BackupTests: XCTestCase {
    func testABackupComesBackUnchanged() throws {
        var profile = AppData()
        profile.hasOnboarded = true
        profile.points = 340
        profile.completedDays = ["2026-12-14", "2026-12-15"]
        profile.records[16].seen = 4
        var scenes = SceneData()
        scenes.readAlong = false
        let back = try Backup.decode(try Backup.encode(profile: profile, scenes: scenes))
        XCTAssertEqual(back.profile, profile)
        XCTAssertEqual(back.scenes, scenes)
        XCTAssertEqual(back.summary, "2 days written, 340 points")
    }

    func testFilesThatAreNotBackupsAreRefused() throws {
        XCTAssertThrowsError(try Backup.decode(Data("hello".utf8))) {
            XCTAssertEqual($0 as? Backup.Failure, .notABackup)
        }
        XCTAssertThrowsError(try Backup.decode(Data(#"{"format":"Something else","version":1}"#.utf8))) {
            XCTAssertEqual($0 as? Backup.Failure, .notABackup)
        }
        XCTAssertThrowsError(try Backup.decode(Data(#"{"format":"FrancNumero backup","version":1}"#.utf8))) {
            XCTAssertEqual($0 as? Backup.Failure, .notABackup)
        }
    }

    func testABackupFromANewerAppIsRefusedPolitely() {
        let file = #"{"format":"FrancNumero backup","version":99,"anything":true}"#
        XCTAssertThrowsError(try Backup.decode(Data(file.utf8))) {
            XCTAssertEqual($0 as? Backup.Failure, .madeByNewerApp)
        }
    }

    @MainActor
    func testRestoringScenesKeepsTheOldOnesAside() {
        let name = "FrancNumeroTests.restore.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        addTeardownBlock { defaults.removePersistentDomain(forName: name) }
        let store = SceneStore(defaults: defaults)
        store.record(kind: .phone, tier: 1, grade: 18, day: "2026-12-15")
        let before = store.data
        var restored = SceneData()
        restored.readAlong = false
        store.replace(with: restored)
        XCTAssertEqual(store.data, restored)
        XCTAssertEqual(SceneStore(defaults: defaults).data, restored)
        let kept = defaults.data(forKey: SceneStore.beforeRestoreKey).flatMap { try? JSONDecoder().decode(SceneData.self, from: $0) }
        XCTAssertEqual(kept, before)
    }
}

final class BulletinTests: XCTestCase {
    // Monday 14 December 2026 to Sunday 20 December.
    private let week = "2026-12-14"
    private var allDays: [String] { BulletinRules.days(of: week) }

    private func quests(_ days: [String]) -> [QuestRecord] {
        days.map { day -> QuestRecord in var q = QuestRecord(day: day, kind: .twoPages, target: 2); q.progress = 2; return q }
    }

    private func make(pages: [String], excused: [String] = [], questDays: [String], test: Int?,
                      firstDay: String? = nil) -> Bulletin {
        BulletinRules.make(week: week, completed: Set(pages), excused: Set(excused), quests: quests(questDays),
                           testCorrect: test, firstDay: firstDay)
    }

    func testWeeksStartOnMonday() {
        XCTAssertEqual(BulletinRules.weekStart(of: "2026-12-14"), "2026-12-14")
        XCTAssertEqual(BulletinRules.weekStart(of: "2026-12-17"), "2026-12-14")
        XCTAssertEqual(BulletinRules.weekStart(of: "2026-12-20"), "2026-12-14")
        XCTAssertEqual(BulletinRules.weekStart(of: "2026-12-21"), "2026-12-21")
        XCTAssertEqual(allDays.last, "2026-12-20")
    }

    func testAPerfectWeekIsTwenty() {
        let b = make(pages: allDays, questDays: allDays, test: 10)
        XCTAssertEqual(b.grade, 20)
        XCTAssertEqual(b.days, 7)
    }

    func testTheWeightsAreThirtyThirtyForty() {
        XCTAssertEqual(make(pages: allDays, questDays: [], test: 10).grade, 14)   // no quests: -6
        XCTAssertEqual(make(pages: [], questDays: allDays, test: 10).grade, 14)   // no pages: -6
        XCTAssertEqual(make(pages: allDays, questDays: allDays, test: 0).grade, 12) // test 0/10: -8
        XCTAssertEqual(make(pages: allDays, questDays: allDays, test: nil).grade, 12)
        XCTAssertEqual(make(pages: Array(allDays.prefix(5)), questDays: Array(allDays.prefix(5)), test: 6).grade, 13)
    }

    func testASkippedTestIsGentleAndDifferent() {
        let skipped = make(pages: allDays, questDays: allDays, test: nil)
        XCTAssertNil(skipped.test)
        XCTAssertEqual(skipped.remark.french, "Il manque le contrôle.")
        XCTAssertNotEqual(make(pages: allDays, questDays: allDays, test: 0).remark.french, skipped.remark.french)
    }

    func testFrozenDaysAndDaysBeforeStartingAreLeftOut() {
        let frozen = Array(allDays[2...3])
        let pages = allDays.filter { !frozen.contains($0) }
        let b = make(pages: pages, excused: frozen, questDays: pages, test: 10)
        XCTAssertEqual(b.days, 5)
        XCTAssertEqual(b.grade, 20)
        let late = make(pages: Array(allDays[2...]), questDays: Array(allDays[2...]), test: 10, firstDay: allDays[2])
        XCTAssertEqual(late.days, 5)
        XCTAssertEqual(late.grade, 20)
    }

    func testAWeekOfOnlyFrozenDaysGivesFullMarksForThoseParts() {
        let b = make(pages: [], excused: allDays, questDays: [], test: 5)
        XCTAssertEqual(b.days, 0)
        XCTAssertEqual(b.grade, 16)   // 12 for the two full parts, 4 for half the test
    }

    func testWhichWeeksNeedAReportCard() {
        // Today is Tuesday 22 December: the week of the 14th is finished, the 21st is not.
        XCTAssertEqual(BulletinRules.weeksToClose(today: "2026-12-22", existing: [], firstDay: "2026-12-16"), ["2026-12-14"])
        XCTAssertEqual(BulletinRules.weeksToClose(today: "2026-12-22", existing: [], firstDay: "2026-12-22"), [])
        XCTAssertEqual(BulletinRules.weeksToClose(today: "2026-12-22", existing: [], firstDay: nil), [])
        let have = [make(pages: [], questDays: [], test: nil)]
        XCTAssertEqual(BulletinRules.weeksToClose(today: "2026-12-29", existing: have, firstDay: "2026-12-01"),
                       ["2026-11-30", "2026-12-07", "2026-12-21"])
        let many = BulletinRules.weeksToClose(today: "2026-12-22", existing: [], firstDay: "2024-01-01")
        XCTAssertEqual(many.count, BulletinRules.weeksKept)
        XCTAssertEqual(many.last, "2026-12-14")
    }

    func testReportCardsSurviveSavingAndOldProfilesStillLoad() throws {
        var profile = AppData()
        profile.bulletins = [make(pages: allDays, questDays: allDays, test: 7)]
        profile.weeklyTests = [week: 7]
        let back = try JSONDecoder().decode(AppData.self, from: JSONEncoder().encode(profile))
        XCTAssertEqual(back, profile)
        let old = try JSONDecoder().decode(AppData.self, from: Data(#"{"points": 5}"#.utf8))
        XCTAssertEqual(old.bulletins, [])
        let damaged = try JSONDecoder().decode(AppData.self, from: Data(#"{"points": 5, "bulletins": "nonsense"}"#.utf8))
        XCTAssertEqual(damaged.points, 5)
    }
}

final class WeeklyTestTests: XCTestCase {
    func testItOpensOnFridayAndStaysOpenUntilSunday() {
        let tests: [String: Int] = [:]
        for day in ["2026-12-14", "2026-12-15", "2026-12-16", "2026-12-17"] {
            XCTAssertEqual(BulletinRules.testStatus(today: day, tests: tests), .notYet)
        }
        for day in ["2026-12-18", "2026-12-19", "2026-12-20"] {
            XCTAssertEqual(BulletinRules.testStatus(today: day, tests: tests), .available(week: "2026-12-14"))
        }
        XCTAssertEqual(BulletinRules.testStatus(today: "2026-12-19", tests: ["2026-12-14": 7]),
                       .done(week: "2026-12-14", correct: 7))
        XCTAssertEqual(BulletinRules.testStatus(today: "2026-12-21", tests: ["2026-12-14": 7]), .notYet)
    }

    func testNumbersMetThisWeekComeFirstAndThereAreAlwaysTen() {
        var records = Array(repeating: MasteryRecord(), count: 101)
        for n in 0...39 { records[n].seen = 3; records[n].lastSeen = "2026-12-01" }
        for n in [21, 33, 38] { records[n].lastSeen = "2026-12-16" }
        var rng = SystemRandomNumberGenerator()
        let picked = BulletinRules.testNumbers(unlocked: Array(0...39), records: records,
                                               today: "2026-12-18", using: &rng)
        XCTAssertEqual(picked.count, 10)
        XCTAssertEqual(Set(picked).count, 10)
        XCTAssertTrue(Set(picked).isSuperset(of: [21, 33, 38]))
        // A beginner who has met nothing is still given ten different unlocked numbers.
        let fresh = BulletinRules.testNumbers(unlocked: Array(0...10), records: Array(repeating: MasteryRecord(), count: 101),
                                              today: "2026-12-18", using: &rng)
        XCTAssertEqual(Set(fresh).count, 10)
        XCTAssertTrue(fresh.allSatisfy { $0 <= 10 })
    }

    func testTheTestHasTenQuestionsOnTheChosenNumbers() {
        var rng = SystemRandomNumberGenerator()
        let numbers = [3, 16, 21, 33, 38, 47, 60, 71, 77, 97]
        let exercises = SessionBuilder.buildTest(pool: numbers, audioAvailable: true, using: &rng)
        XCTAssertEqual(exercises.count, 10)
        XCTAssertEqual(Set(exercises.map { $0.number }), Set(numbers))
    }
}

final class BulletinDisplayTests: XCTestCase {
    func testTheSummaryLineReadsNaturally() {
        let full = Bulletin(week: "2026-12-14", pages: 5, days: 7, quests: 4, test: 9, grade: 16)
        XCTAssertEqual(full.summaryLine, "5 of 7 days, 4 quests, test 9/10")
        let thin = Bulletin(week: "2026-12-14", pages: 1, days: 1, quests: 1, test: nil, grade: 12)
        XCTAssertEqual(thin.summaryLine, "1 of 1 day, 1 quest, test missed")
        let frozen = Bulletin(week: "2026-12-14", pages: 0, days: 0, quests: 0, test: 5, grade: 16)
        XCTAssertEqual(frozen.summaryLine, "freeze days only, 0 quests, test 5/10")
    }
}

final class BulletinStartTests: XCTestCase {
    private func card(_ week: String, test: Int?) -> Bulletin {
        Bulletin(week: week, pages: 7, days: 7, quests: 0, test: test, grade: 6)
    }

    func testWeeksBeforeGradingBeganAreNotClosed() {
        let weeks = BulletinRules.weeksToClose(today: "2026-12-22", existing: [], firstDay: "2026-11-01",
                                               notBefore: "2026-12-14")
        XCTAssertEqual(weeks, ["2026-12-14"])
        XCTAssertEqual(BulletinRules.weeksToClose(today: "2026-12-19", existing: [], firstDay: "2026-11-01",
                                                  notBefore: "2026-12-14"), [])
    }

    func testOldUnfairReportCardsAreRemovedOnce() {
        let saved = [card("2026-11-30", test: nil), card("2026-12-07", test: nil), card("2026-12-14", test: 9)]
        let kept = BulletinRules.withoutUnfairBackfill(saved, gradingStarts: "2026-12-21")
        XCTAssertEqual(kept.map { $0.week }, ["2026-12-14"])
        // A missed test from the grading period itself is a real result and stays.
        XCTAssertEqual(BulletinRules.withoutUnfairBackfill([card("2026-12-14", test: nil)],
                                                           gradingStarts: "2026-12-14").count, 1)
    }

    func testTheStartWeekIsSavedAndOldProfilesHaveNone() throws {
        var profile = AppData()
        XCTAssertNil(profile.bulletinsFrom)
        profile.bulletinsFrom = "2026-12-14"
        let back = try JSONDecoder().decode(AppData.self, from: JSONEncoder().encode(profile))
        XCTAssertEqual(back.bulletinsFrom, "2026-12-14")
        XCTAssertNil(try JSONDecoder().decode(AppData.self, from: Data(#"{"points": 1}"#.utf8)).bulletinsFrom)
    }
}

final class DateSceneTests: XCTestCase {
    private let frame = DateScene.frames[0]

    func testADateWithoutAYearIsDayAndMonth() {
        let item = DateScene.item(frame: frame, day: 1, month: 3, year: nil)
        XCTAssertEqual(item.spoken, "Mon anniversaire, c’est le premier mars.")
        XCTAssertEqual(item.answers, ["01", "03"])
        XCTAssertEqual(item.layout, .date(year: false))
        XCTAssertEqual(item.chunks.map { $0.words }, ["le premier", "mars"])
        XCTAssertEqual(item.numbers.count, 2)
        XCTAssertNil(item.numbers[0])
    }

    func testADateWithAYearSaysItTheFrenchWayAndFeedsTheChart() {
        let item = DateScene.item(frame: frame, day: 23, month: 7, year: 2031)
        XCTAssertTrue(item.spoken.contains("le vingt-trois juillet deux mille trente et un"), item.spoken)
        XCTAssertEqual(item.answers, ["23", "07", "2031"])
        XCTAssertEqual(item.layout, .date(year: true))
        XCTAssertEqual(item.numbers, [23, nil, 31])
        let old = DateScene.item(frame: frame, day: 14, month: 12, year: 1989)
        XCTAssertTrue(old.spoken.contains("mille neuf cent quatre-vingt-neuf"), old.spoken)
        XCTAssertEqual(old.numbers, [14, nil, 89])
    }

    func testMonthLengthsAndLeapYears() {
        XCTAssertEqual(DateScene.daysIn(month: 2, year: 2024), 29)
        XCTAssertEqual(DateScene.daysIn(month: 2, year: 2100), 28)
        XCTAssertEqual(DateScene.daysIn(month: 2, year: 2000), 29)
        XCTAssertEqual(DateScene.daysIn(month: 4, year: 2026), 30)
        XCTAssertEqual(DateScene.daysIn(month: 12, year: 2026), 31)
    }

    func testGeneratedDatesAreAlwaysRealAndWithinWhatIsUnlocked() {
        var rng = SeededGenerator(seed: 11)
        for limit in [19, 25, 100] {
            for tier in 1...3 {
                let context = SceneFactory.Context(limit: limit, tier: tier, year: 2026)
                for _ in 0..<30 {
                    let items = SceneFactory.items(kind: .date, context: context, using: &rng)
                    XCTAssertEqual(items.count, 5)
                    for item in items {
                        let day = Int(item.answers[0])!, month = Int(item.answers[1])!
                        XCTAssertTrue((1...12).contains(month), item.spoken)
                        let year = item.answers.count > 2 ? Int(item.answers[2])! : 2024
                        XCTAssertLessThanOrEqual(day, DateScene.daysIn(month: month, year: year), item.spoken)
                        XCTAssertLessThanOrEqual(day, max(limit, 19), item.spoken)
                        XCTAssertGreaterThanOrEqual(day, 1)
                    }
                }
            }
        }
    }

    func testYearsComeFromNormalAndOnlyOnceZeroToOneHundredIsUnlocked() {
        var rng = SeededGenerator(seed: 3)
        func withYear(limit: Int, tier: Int) -> Bool {
            let context = SceneFactory.Context(limit: limit, tier: tier, year: 2026)
            return (0..<20).contains { _ in
                SceneFactory.items(kind: .date, context: context, using: &rng)
                    .contains { $0.layout == .date(year: true) }
            }
        }
        XCTAssertFalse(withYear(limit: 100, tier: 1))
        XCTAssertFalse(withYear(limit: 60, tier: 2))
        XCTAssertTrue(withYear(limit: 100, tier: 2))
        XCTAssertTrue(withYear(limit: 100, tier: 3))
    }

    func testARoundIsFiveDifferentSituations() {
        var rng = SeededGenerator(seed: 8)
        for _ in 0..<30 {
            let items = SceneFactory.items(kind: .date, context: SceneFactory.Context(limit: 100, tier: 2, year: 2026), using: &rng)
            XCTAssertEqual(Set(items.map { $0.context }).count, 5)
        }
    }

    func testYearsStayInTheFutureForExpiriesAndBeforeTheNowForBirths() {
        XCTAssertGreaterThan(DateScene.Years.expiry.range(thisYear: 2026, wide: false).lowerBound, 2026)
        XCTAssertLessThan(DateScene.Years.birth.range(thisYear: 2026, wide: true).upperBound, 2026)
        XCTAssertGreaterThanOrEqual(DateScene.Years.soon.range(thisYear: 2026, wide: false).lowerBound, 2026)
    }
}

final class DatePadTests: XCTestCase {
    func testTheDayThenTheMonthThenTheYear() {
        var pad = PadState(layout: .date(year: true))
        XCTAssertEqual(pad.activeSlot, 0)
        pad.digit(2); pad.digit(3)
        XCTAssertEqual(pad.activeSlot, 1)
        pad.selectMonth(7)
        XCTAssertEqual(pad.entries[1], "07")
        XCTAssertEqual(pad.activeSlot, 2)
        XCTAssertFalse(pad.isComplete)
        pad.digit(0)                                  // a year never starts with 0
        XCTAssertEqual(pad.entries[2], "")
        for digit in [2, 0, 3, 1] { pad.digit(digit) }
        pad.digit(9)                                  // the boxes are full
        XCTAssertEqual(pad.values, ["23", "07", "2031"])
        XCTAssertTrue(pad.isComplete)
        XCTAssertNil(pad.activeSlot)
    }

    func testAnotherMonthReplacesTheFirstAndBackspaceGoesBackwards() {
        var pad = PadState(layout: .date(year: true))
        pad.digit(1); pad.digit(4)
        pad.selectMonth(12)
        pad.selectMonth(3)
        XCTAssertEqual(pad.entries[1], "03")
        pad.digit(1); pad.digit(9)
        pad.backspace()
        XCTAssertEqual(pad.entries[2], "1")
        pad.backspace()
        pad.backspace()
        XCTAssertEqual(pad.entries[1], "")           // the month is cleared whole, not to "0"
        pad.backspace()
        XCTAssertEqual(pad.entries[0], "1")
        pad.selectMonth(13)
        XCTAssertEqual(pad.entries[1], "")
    }

    func testWithoutAYearTheDayAndMonthAreEnough() {
        var pad = PadState(layout: .date(year: false))
        pad.digit(0); pad.digit(1)
        XCTAssertFalse(pad.isComplete)
        pad.selectMonth(3)
        XCTAssertTrue(pad.isComplete)
        XCTAssertEqual(pad.values, ["01", "03"])
    }

    func testADateRoundIsGradedBoxByBox() {
        let item = DateScene.item(frame: DateScene.frames[0], day: 23, month: 7, year: 2031)
        var round = SceneRound(kind: .date, tier: 2, items: [item])
        var pad = PadState(layout: item.layout)
        pad.digit(2); pad.digit(3); pad.selectMonth(7)
        for digit in [2, 0, 3, 1] { pad.digit(digit) }
        let grade = round.submit(pad)
        XCTAssertEqual(grade?.marks, SceneRound.marksPerItem)
        XCTAssertEqual(grade?.slotOK, [true, true, true])
    }
}

final class ClassRulesTests: XCTestCase {
    private func passed(_ exams: ExamID...) -> [String: ExamResult] {
        Dictionary(uniqueKeysWithValues: exams.map { ($0.rawValue, ExamResult(best: 12, sittings: 1, passedOn: "2026-12-20")) })
    }

    private func scenesPassedAtNormal(_ kinds: [SceneKind]) -> SceneData {
        var scenes = SceneData()
        for kind in kinds {
            _ = scenes.record(kind: kind, tier: 1, grade: 16, day: "2026-12-20")
            _ = scenes.record(kind: kind, tier: 2, grade: 16, day: "2026-12-20")
        }
        return scenes
    }

    func testMentionsFollowTheFrenchBands() {
        XCTAssertNil(Mention.forGrade(9))
        XCTAssertEqual(Mention.forGrade(10), .passable)
        XCTAssertEqual(Mention.forGrade(12), .assezBien)
        XCTAssertEqual(Mention.forGrade(15), .bien)
        XCTAssertEqual(Mention.forGrade(16), .tresBien)
        XCTAssertTrue(Mention.bien > Mention.assezBien)
    }

    func testPrimaireClassesFollowChaptersClearedInARow() {
        func cls(_ cleared: [Bool]) -> SchoolClass? { ClassRules.standing(chapterCleared: cleared, exams: [:]).current }
        XCTAssertEqual(cls([false, false, false, false, false, false, false]), .cp)
        XCTAssertEqual(cls([true, false, false, false, false, false, false]), .ce1)
        XCTAssertEqual(cls([true, true, false, false, false, false, false]), .ce2)
        XCTAssertEqual(cls([true, true, true, false, false, false, false]), .cm1)
        XCTAssertEqual(cls([true, true, true, true, false, false, false]), .cm2)
        XCTAssertEqual(cls([false, true, true, true, true, true, true]), .cp)   // a gap doesn't skip a class
        let cm2 = ClassRules.standing(chapterCleared: [true, true, true, true, false, false, false], exams: [:])
        XCTAssertEqual(cm2.nextExam, .entree)
    }

    func testTheEntranceExamNeedsEveryChapter() {
        let none = SceneData()
        XCTAssertEqual(ClassRules.eligibility(for: .entree, chapterCleared: [true, true, true, true, true, true, false],
                                              exams: [:], scenes: none),
                       .notYet("Clear every chapter on the Tableau first, up to 90 to 100."))
        XCTAssertEqual(ClassRules.eligibility(for: .entree, chapterCleared: Array(repeating: true, count: 7),
                                              exams: [:], scenes: none), .ready)
    }

    func testCollegeClassesFollowPassedExamsInOrder() {
        let all = Array(repeating: true, count: 7)
        func standing(_ exams: [String: ExamResult]) -> ClassStanding { ClassRules.standing(chapterCleared: all, exams: exams) }
        XCTAssertEqual(standing(passed(.entree)).current, .sixieme)
        XCTAssertEqual(standing(passed(.entree, .sixieme)).current, .cinquieme)
        XCTAssertEqual(standing(passed(.entree, .sixieme, .cinquieme)).current, .quatrieme)
        XCTAssertEqual(standing(passed(.entree, .sixieme, .cinquieme, .quatrieme)).current, .troisieme)
        XCTAssertEqual(standing(passed(.entree, .sixieme, .cinquieme, .quatrieme)).nextExam, .brevet)
        let done = standing(passed(.entree, .sixieme, .cinquieme, .quatrieme, .brevet))
        XCTAssertTrue(done.graduated)
        XCTAssertNil(done.current)
        // An exam passed out of order does not skip a class.
        XCTAssertEqual(standing(passed(.entree, .cinquieme)).current, .sixieme)
    }

    func testASceneExamNeedsTheEarlierExamAndTheSceneAtNormal() {
        let cleared = Array(repeating: true, count: 7)
        let notYet = ClassRules.eligibility(for: .sixieme, chapterCleared: cleared, exams: passed(.entree),
                                            scenes: SceneData())
        XCTAssertEqual(notYet, .notYet("Pass Au téléphone at Normal first (15 out of 20)."))
        XCTAssertEqual(ClassRules.eligibility(for: .sixieme, chapterCleared: cleared, exams: [:],
                                              scenes: scenesPassedAtNormal([.phone])),
                       .notYet("Pass the entrance exam for 6e first."))
        XCTAssertEqual(ClassRules.eligibility(for: .sixieme, chapterCleared: cleared, exams: passed(.entree),
                                              scenes: scenesPassedAtNormal([.phone])), .ready)
    }

    func testTheBrevetNeedsAllFourScenes() {
        let cleared = Array(repeating: true, count: 7)
        let exams = passed(.entree, .sixieme, .cinquieme, .quatrieme)
        XCTAssertEqual(ExamID.brevet.plan, .rounds([
            ExamID.SceneRoundPlan(kind: .phone, tier: 2), ExamID.SceneRoundPlan(kind: .price, tier: 3),
            ExamID.SceneRoundPlan(kind: .time, tier: 2), ExamID.SceneRoundPlan(kind: .date, tier: 3)]))
        XCTAssertEqual(ClassRules.eligibility(for: .brevet, chapterCleared: cleared, exams: exams,
                                              scenes: scenesPassedAtNormal([.phone, .price, .time])),
                       .notYet("Pass Une date at Normal first (15 out of 20)."))
        XCTAssertEqual(ClassRules.eligibility(for: .brevet, chapterCleared: cleared, exams: exams,
                                              scenes: scenesPassedAtNormal([.phone, .price, .time, .date])), .ready)
    }

    func testMarkingAnExam() {
        XCTAssertEqual(ClassRules.grade(roundMarks: [14, 17]), 16)
        XCTAssertEqual(ClassRules.grade(roundMarks: [10, 11]), 11)
        XCTAssertEqual(ClassRules.grade(roundMarks: []), 0)
        XCTAssertEqual(ClassRules.grade(correct: 7, total: 10), 14)
        XCTAssertEqual(ClassRules.grade(correct: 10, total: 10), 20)
    }

    func testAFailedSittingLosesNothingAndABetterOneRaisesTheMention() {
        var results: [String: ExamResult] = [:]
        let fail = ClassRules.record(&results, exam: .sixieme, grade: 8, day: "2026-12-20")
        XCTAssertFalse(fail.passed)
        XCTAssertNil(fail.mention)
        XCTAssertNil(results["6e"]?.passedOn)

        let first = ClassRules.record(&results, exam: .sixieme, grade: 11, day: "2026-12-21")
        XCTAssertTrue(first.firstPass)
        XCTAssertEqual(first.mention, .passable)
        XCTAssertTrue(first.improvedMention)

        let better = ClassRules.record(&results, exam: .sixieme, grade: 15, day: "2026-12-22")
        XCTAssertFalse(better.firstPass)
        XCTAssertTrue(better.improvedMention)

        let worse = ClassRules.record(&results, exam: .sixieme, grade: 5, day: "2026-12-23")
        XCTAssertFalse(worse.passed)
        XCTAssertFalse(worse.improvedMention)
        XCTAssertEqual(results["6e"]?.best, 15)
        XCTAssertEqual(results["6e"]?.sittings, 4)
        XCTAssertEqual(results["6e"]?.passedOn, "2026-12-21")     // a later failure never undoes a pass
        XCTAssertEqual(results["6e"]?.mention, .bien)
    }

    func testRevisionNumbersAreTheMissedOnesOnceEach() {
        XCTAssertEqual(ClassRules.revisionNumbers(missed: [71, 16, 71, 97, 16]), [71, 16, 97])
        XCTAssertEqual(ClassRules.revisionNumbers(missed: Array(1...20)).count, 8)
        XCTAssertEqual(ClassRules.revisionNumbers(missed: []), [])
    }

    func testOnlyLearnersWhoHadClearedEverythingAreCredited() {
        var existing: [String: ExamResult] = [:]
        XCTAssertTrue(ClassRules.creditExistingLearner(chapterCleared: Array(repeating: true, count: 7), exams: &existing))
        XCTAssertEqual(existing["entree"]?.credit, true)
        XCTAssertEqual(ClassRules.standing(chapterCleared: Array(repeating: true, count: 7), exams: existing).current, .sixieme)

        var partway: [String: ExamResult] = [:]
        XCTAssertFalse(ClassRules.creditExistingLearner(chapterCleared: [true, true, true, true, true, true, false], exams: &partway))
        XCTAssertTrue(partway.isEmpty)

        var already = passed(.entree)
        XCTAssertFalse(ClassRules.creditExistingLearner(chapterCleared: Array(repeating: true, count: 7), exams: &already))
    }

    func testExamResultsSurviveSavingAndOldProfilesHaveNone() throws {
        var profile = AppData()
        profile.exams = passed(.entree)
        profile.classesStarted = "2026-12-21"
        let back = try JSONDecoder().decode(AppData.self, from: JSONEncoder().encode(profile))
        XCTAssertEqual(back, profile)
        let old = try JSONDecoder().decode(AppData.self, from: Data(#"{"points": 1}"#.utf8))
        XCTAssertEqual(old.exams, [:])
        XCTAssertNil(old.classesStarted)
        let damaged = try JSONDecoder().decode(AppData.self, from: Data(#"{"points": 1, "exams": 5}"#.utf8))
        XCTAssertEqual(damaged.points, 1)
    }
}

final class ExamScreensRulesTests: XCTestCase {
    func testTheEntranceExamLeansOnTheHardNumbers() {
        var rng = SeededGenerator(seed: 21)
        for _ in 0..<30 {
            let numbers = ClassRules.entranceNumbers(using: &rng)
            XCTAssertEqual(numbers.count, 10)
            XCTAssertEqual(Set(numbers).count, 10)
            XCTAssertEqual(numbers.filter { $0 >= 70 }.count, 6)
            XCTAssertTrue(numbers.allSatisfy { (0...100).contains($0) })
        }
    }

    func testARoundReportsTheNumbersThatWereMissed() {
        let item = DateScene.item(frame: DateScene.frames[0], day: 23, month: 7, year: nil)
        var round = SceneRound(kind: .date, tier: 2, items: [item])
        var pad = PadState(layout: item.layout)
        pad.digit(2); pad.digit(4); pad.selectMonth(7)     // the day is wrong, the month is right
        _ = round.submit(pad)
        XCTAssertEqual(round.missedNumbers, [23])

        var clean = SceneRound(kind: .date, tier: 2, items: [item])
        var right = PadState(layout: item.layout)
        right.digit(2); right.digit(3); right.selectMonth(7)
        _ = clean.submit(right)
        XCTAssertEqual(clean.missedNumbers, [])
    }

    func testEveryClassHasAFullName() {
        for schoolClass in SchoolClass.allCases { XCTAssertFalse(schoolClass.fullName.isEmpty) }
        XCTAssertEqual(SchoolClass.sixieme.fullName, "Sixième")
    }
}

final class BacBlancAndStickersTests: XCTestCase {
    func testABetterSittingIsMarkedAsANewBest() {
        var results: [String: ExamResult] = [:]
        XCTAssertTrue(ClassRules.record(&results, exam: .sixieme, grade: 11, day: "2026-12-22").newBest)
        XCTAssertFalse(ClassRules.record(&results, exam: .sixieme, grade: 11, day: "2026-12-23").newBest)
        XCTAssertFalse(ClassRules.record(&results, exam: .sixieme, grade: 9, day: "2026-12-23").newBest)
        let better = ClassRules.record(&results, exam: .sixieme, grade: 13, day: "2026-12-24")
        XCTAssertTrue(better.newBest)
        XCTAssertTrue(better.improvedMention)
    }

    func testTheBacBlancKeepsOnlyTheBestScore() {
        XCTAssertEqual(ClassRules.bacBlancRounds.count, 4)
        XCTAssertTrue(ClassRules.bacBlancRounds.allSatisfy { $0.tier == 3 })
        XCTAssertEqual(Set(ClassRules.bacBlancRounds.map { $0.kind }), Set(SceneKind.allCases))
        var record = BacBlanc()
        let first = ClassRules.recordBacBlanc(&record, grade: 14)
        XCTAssertTrue(first.newBest)
        XCTAssertEqual(record, BacBlanc(best: 14, sittings: 1))
        let lower = ClassRules.recordBacBlanc(&record, grade: 12)
        XCTAssertFalse(lower.newBest)
        XCTAssertEqual(record, BacBlanc(best: 14, sittings: 2))
        let higher = ClassRules.recordBacBlanc(&record, grade: 17)
        XCTAssertTrue(higher.newBest)
        XCTAssertTrue(higher.improvedMention)
        XCTAssertEqual(record.best, 17)
    }

    func testStickersForATresBienAndTheBrevet() {
        var results: [String: ExamResult] = [:]
        let great = ClassRules.record(&results, exam: .sixieme, grade: 17, day: "2026-12-22")
        XCTAssertEqual(ClassRules.gommettes(earnedBy: great, exam: .sixieme), ["tresbien"])
        let brevet = ClassRules.record(&results, exam: .brevet, grade: 11, day: "2026-12-22")
        XCTAssertEqual(ClassRules.gommettes(earnedBy: brevet, exam: .brevet), ["brevet"])
        let again = ClassRules.record(&results, exam: .brevet, grade: 12, day: "2026-12-23")
        XCTAssertEqual(ClassRules.gommettes(earnedBy: again, exam: .brevet), [])
        let failed = ClassRules.record(&results, exam: .cinquieme, grade: 7, day: "2026-12-23")
        XCTAssertEqual(ClassRules.gommettes(earnedBy: failed, exam: .cinquieme), [])
    }

    func testTheNewStickersExistOnce() {
        let ids = Gommettes.all.map { $0.id }
        XCTAssertEqual(Set(ids).count, ids.count)
        for id in ["tresbien", "brevet", "fondateur"] { XCTAssertNotNil(Gommettes.def(for: id), id) }
    }

    func testTheBacBlancSurvivesSavingAndOldProfilesStartEmpty() throws {
        var profile = AppData()
        profile.bacBlanc = BacBlanc(best: 15, sittings: 3)
        let back = try JSONDecoder().decode(AppData.self, from: JSONEncoder().encode(profile))
        XCTAssertEqual(back.bacBlanc, BacBlanc(best: 15, sittings: 3))
        XCTAssertEqual(try JSONDecoder().decode(AppData.self, from: Data(#"{"points": 1}"#.utf8)).bacBlanc, BacBlanc())
    }
}

final class VirtualClassTests: XCTestCase {
    private func you(grade: Int, week: String = "2026-12-14") -> Bulletin {
        Bulletin(week: week, pages: 6, days: 7, quests: 5, test: 8, grade: grade)
    }

    func testTheSameSeedAndWeekGiveTheSameClass() {
        let a = ClassmateRules.makeResult(week: "2026-12-14", key: "6e", seed: 42, weeksIn: 3, recentGrades: [14, 15])
        let b = ClassmateRules.makeResult(week: "2026-12-14", key: "6e", seed: 42, weeksIn: 3, recentGrades: [14, 15])
        XCTAssertEqual(a, b)
        XCTAssertEqual(a.members.count, ClassmateRules.size)
        let other = ClassmateRules.makeResult(week: "2026-12-21", key: "6e", seed: 42, weeksIn: 4, recentGrades: [14, 15])
        XCTAssertNotEqual(a.members.map { $0.grade }, other.members.map { $0.grade })
    }

    func testTheCastHasNineDistinctNamesAndANewClassHasNewClassmates() {
        let sixth = ClassmateRules.names(seed: 7, key: "6e")
        XCTAssertEqual(Set(sixth).count, 9)
        XCTAssertNotEqual(sixth, ClassmateRules.names(seed: 7, key: "5e"))
        XCTAssertEqual(sixth, ClassmateRules.names(seed: 7, key: "6e"))
        XCTAssertGreaterThanOrEqual(ClassmateRules.namePool.count, 27)
        XCTAssertEqual(Set(ClassmateRules.namePool).count, ClassmateRules.namePool.count)
    }

    func testTemperamentsGiveABelievableSpreadOfWeeks() {
        var totals = [Double](repeating: 0, count: 9)
        let weeks = 200
        for w in 0..<weeks {
            let result = ClassmateRules.makeResult(week: "w\(w)", key: "6e", seed: 5, weeksIn: 0, recentGrades: [])
            for member in result.members { totals[member.slot] += Double(member.grade) }
        }
        let means = totals.map { $0 / Double(weeks) }
        XCTAssertGreaterThan(means[1], 16)          // the one at the top
        XCTAssertLessThan(means[7], 11)             // the one often away
        XCTAssertGreaterThan(means[1], means[0])
        XCTAssertTrue(means.allSatisfy { $0 > 5 && $0 < 20 })
    }

    func testTheClassOnlyDriftsPartwayTowardsTheLearner() {
        XCTAssertEqual(ClassmateRules.adaptation(recentGrades: []), 0)
        XCTAssertEqual(ClassmateRules.adaptation(recentGrades: [20, 20, 20]), 0.08, accuracy: 1e-9)
        XCTAssertEqual(ClassmateRules.adaptation(recentGrades: [0, 0]), -0.06, accuracy: 1e-9)
        XCTAssertEqual(ClassmateRules.adaptation(recentGrades: [13]), 0, accuracy: 1e-9)
    }

    func testTiesShareAPlaceAndYouComeFirstAmongEquals() {
        let members = [
            ClassMember(slot: 0, name: "Amina", pages: 7, quests: 7, test: 10, grade: 19),
            ClassMember(slot: 1, name: "Camille", pages: 6, quests: 5, test: 8, grade: 15),
            ClassMember(slot: 2, name: "Lucas", pages: 5, quests: 3, test: 6, grade: 12)
        ]
        let result = ClassWeekResult(week: "2026-12-14", key: "6e", members: members)
        XCTAssertEqual(ClassmateRules.rank(of: you(grade: 15), in: result), 2)
        XCTAssertEqual(ClassmateRules.rank(of: you(grade: 20), in: result), 1)
        XCTAssertEqual(ClassmateRules.rank(of: you(grade: 5), in: result), 4)
        let table = ClassmateRules.table(you: you(grade: 15), result: result)
        XCTAssertEqual(table.map { $0.name }, ["Amina", "You", "Camille", "Lucas"])
        XCTAssertEqual(table.filter { $0.isYou }.count, 1)
    }

    func testWhoToChase() {
        let members = [
            ClassMember(slot: 0, name: "Amina", pages: 7, quests: 7, test: 10, grade: 19),
            ClassMember(slot: 1, name: "Camille", pages: 6, quests: 5, test: 8, grade: 15),
            ClassMember(slot: 2, name: "Lucas", pages: 5, quests: 3, test: 6, grade: 12)
        ]
        XCTAssertEqual(ClassmateRules.target(yourLast: 13, members: members, yourBest: 14), .classmate(name: "Camille", grade: 15))
        XCTAssertEqual(ClassmateRules.target(yourLast: 15, members: members, yourBest: 15), .classmate(name: "Amina", grade: 19))
        XCTAssertEqual(ClassmateRules.target(yourLast: 20, members: members, yourBest: 20), nil)
        XCTAssertEqual(ClassmateRules.target(yourLast: 19, members: members, yourBest: 20), .yourBest(grade: 20))
    }

    func testWhatYouNeedOnFriday() {
        let week = "2026-12-14"                                   // a Monday
        let days = BulletinRules.days(of: week)
        let done = Set(days.prefix(3))                             // Monday to Wednesday done, today is Thursday
        // With every page and quest from here on, days and quests are full: 12 out of 20, plus 0.8
        // for each right answer on the test. Six right makes 16.8, which rounds to 17.
        XCTAssertEqual(ClassmateRules.need(target: 17, week: week, today: days[3], completed: done, excused: [],
                                           questsDone: done, firstDay: nil, testTaken: nil),
                       .need(testOutOfTen: 6))
        XCTAssertEqual(ClassmateRules.need(target: 20, week: week, today: days[3], completed: done, excused: [],
                                           questsDone: done, firstDay: nil, testTaken: nil),
                       .need(testOutOfTen: 10))
    }

    func testAnEasyTargetIsOnTrackAndAnImpossibleOneIsOutOfReach() {
        let week = "2026-12-14"
        let days = BulletinRules.days(of: week)
        let none: Set<String> = []
        XCTAssertEqual(ClassmateRules.need(target: 10, week: week, today: days[0], completed: none, excused: [],
                                           questsDone: none, firstDay: nil, testTaken: nil), .onTrack)
        // Three days already missed this week: even a perfect test cannot reach 19.
        XCTAssertEqual(ClassmateRules.need(target: 19, week: week, today: days[3], completed: none, excused: [],
                                           questsDone: none, firstDay: nil, testTaken: nil), .outOfReach)
        // The test is already taken, so the answer is settled.
        let done = Set(days)
        XCTAssertEqual(ClassmateRules.need(target: 18, week: week, today: days[5], completed: done, excused: [],
                                           questsDone: done, firstDay: nil, testTaken: 9), .onTrack)
        XCTAssertEqual(ClassmateRules.need(target: 20, week: week, today: days[5], completed: done, excused: [],
                                           questsDone: done, firstDay: nil, testTaken: 9), .outOfReach)
    }

    func testTheGradeFormulaIsTheOneTheBulletinUses() {
        XCTAssertEqual(BulletinRules.grade(attendance: 1, homework: 1, test: 1), 20)
        XCTAssertEqual(BulletinRules.grade(attendance: 1, homework: 1, test: nil), 12)
        XCTAssertEqual(BulletinRules.grade(attendance: 5.0 / 7, homework: 5.0 / 7, test: 0.6), 13)
    }

    func testTheClassSurvivesSavingAndOldProfilesHaveNone() throws {
        var profile = AppData()
        profile.classSeed = 99
        profile.showClass = false
        profile.classResults = [ClassmateRules.makeResult(week: "2026-12-14", key: "6e", seed: 99, weeksIn: 0, recentGrades: [])]
        let back = try JSONDecoder().decode(AppData.self, from: JSONEncoder().encode(profile))
        XCTAssertEqual(back, profile)
        let old = try JSONDecoder().decode(AppData.self, from: Data(#"{"points": 1}"#.utf8))
        XCTAssertEqual(old.classResults, [])
        XCTAssertTrue(old.showClass)
        XCTAssertNil(old.classSeed)
    }

    func testTheStableHashNeverChanges() {
        XCTAssertEqual(ClassRandom.stableHash("6e"), ClassRandom.stableHash("6e"))
        XCTAssertNotEqual(ClassRandom.stableHash("6e"), ClassRandom.stableHash("5e"))
        var first = ClassRandom(seed: 1), second = ClassRandom(seed: 1)
        XCTAssertEqual(first.next(), second.next())
    }
}

final class AccessibilityTests: XCTestCase {
    func testShowingTheWordsAsASettingIsNeverCountedAsHelp() {
        let item = DateScene.item(frame: DateScene.frames[0], day: 23, month: 7, year: nil)
        func perfect(_ round: inout SceneRound) -> SceneGrade? {
            var pad = PadState(layout: item.layout)
            pad.digit(2); pad.digit(3); pad.selectMonth(7)
            return round.submit(pad)
        }
        var withWords = SceneRound(kind: .date, tier: 2, items: [item], transcript: true)
        let grade = perfect(&withWords)
        XCTAssertEqual(grade?.marks, SceneRound.marksPerItem)
        XCTAssertEqual(grade?.helped, false)

        var readingAlong = SceneRound(kind: .date, tier: 1, items: [item], readAlong: true)
        XCTAssertEqual(perfect(&readingAlong)?.helped, true)
    }

    func testTheWordsSettingSurvivesSavingAndIsOffByDefault() throws {
        XCTAssertFalse(AppData().showWords)
        var profile = AppData()
        profile.showWords = true
        let back = try JSONDecoder().decode(AppData.self, from: JSONEncoder().encode(profile))
        XCTAssertTrue(back.showWords)
        XCTAssertFalse(try JSONDecoder().decode(AppData.self, from: Data(#"{"points": 1}"#.utf8)).showWords)
    }

    func testThePrivacyManifestDeclaresNoTrackingAndNoCollectedData() throws {
        let bundles = Bundle.allBundles + Bundle.allFrameworks
        let url = bundles.compactMap { $0.url(forResource: "PrivacyInfo", withExtension: "xcprivacy") }.first
        try XCTSkipIf(url == nil, "The tests are not hosted by the app, so its manifest can't be found.")
        let data = try Data(contentsOf: url!)
        let manifest = try XCTUnwrap(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        XCTAssertEqual(manifest["NSPrivacyTracking"] as? Bool, false)
        XCTAssertEqual((manifest["NSPrivacyCollectedDataTypes"] as? [Any])?.count, 0)
        let apis = try XCTUnwrap(manifest["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
        XCTAssertEqual(apis.first?["NSPrivacyAccessedAPIType"] as? String, "NSPrivacyAccessedAPICategoryUserDefaults")
        XCTAssertEqual(apis.first?["NSPrivacyAccessedAPITypeReasons"] as? [String], ["CA92.1"])
    }
}

final class ReminderRulesTests: XCTestCase {
    func testRemindersStopForTheDayOnceThePageIsWrittenOrTheDayIsOff() {
        XCTAssertFalse(ReminderRules.quietToday(pageDone: false, dayOff: nil, today: "2026-12-23"))
        XCTAssertTrue(ReminderRules.quietToday(pageDone: true, dayOff: nil, today: "2026-12-23"))
        XCTAssertTrue(ReminderRules.quietToday(pageDone: false, dayOff: "2026-12-23", today: "2026-12-23"))
        XCTAssertTrue(ReminderRules.quietToday(pageDone: true, dayOff: "2026-12-23", today: "2026-12-23"))
    }

    func testADayOffOnlyCoversThatDay() {
        // Yesterday's day off has no effect on today.
        XCTAssertFalse(ReminderRules.quietToday(pageDone: false, dayOff: "2026-12-22", today: "2026-12-23"))
    }

    func testTheDayOffSurvivesSavingAndOldProfilesHaveNone() throws {
        var profile = AppData()
        profile.dayOff = "2026-12-23"
        let back = try JSONDecoder().decode(AppData.self, from: JSONEncoder().encode(profile))
        XCTAssertEqual(back.dayOff, "2026-12-23")
        XCTAssertNil(try JSONDecoder().decode(AppData.self, from: Data(#"{"points": 1}"#.utf8)).dayOff)
    }
}

final class DayOffTests: XCTestCase {
    private func profile(lastDay: String = "2026-12-22", run: Int = 5) -> AppData {
        var d = AppData()
        d.streak.current = run
        d.streak.best = run
        d.streak.lastDay = lastDay
        return d
    }

    func testADayOffOnlyCoversARunThatIsAliveWithAFreezeLeft() {
        XCTAssertTrue(DayOffRules.canCover(status: .waiting, run: 5, freezesLeft: 2, pageDone: false))
        XCTAssertFalse(DayOffRules.canCover(status: .waiting, run: 5, freezesLeft: 0, pageDone: false))
        XCTAssertFalse(DayOffRules.canCover(status: .waiting, run: 0, freezesLeft: 2, pageDone: false))
        XCTAssertFalse(DayOffRules.canCover(status: .protected, run: 5, freezesLeft: 2, pageDone: false))
        XCTAssertFalse(DayOffRules.canCover(status: .broken, run: 5, freezesLeft: 2, pageDone: false))
        XCTAssertFalse(DayOffRules.canCover(status: .waiting, run: 5, freezesLeft: 2, pageDone: true))
    }

    func testACoveredDayOffKeepsTheRunGoingWithoutAPage() {
        var d = profile()
        DayOffRules.apply(&d, today: "2026-12-23", covers: true)
        XCTAssertEqual(d.dayOff, "2026-12-23")
        XCTAssertTrue(d.excusedDays.contains("2026-12-23"))
        XCTAssertEqual(d.streak.lastDay, "2026-12-23")
        XCTAssertEqual(StreakEngine.displayStreak(d.streak, today: "2026-12-23", excused: d.excusedDays), 5)
        // Tomorrow the run is alive and waiting, and a page then carries it on.
        XCTAssertEqual(StreakEngine.status(d.streak, today: "2026-12-24", excused: d.excusedDays), .waiting)
        XCTAssertEqual(StreakEngine.complete(d.streak, today: "2026-12-24").state.current, 6)
        // It cost one freeze this month.
        XCTAssertEqual(FreezeRules.left(inMonth: "2026-12", excused: d.excusedDays), FreezeRules.monthlyAllowance - 1)
    }

    func testWritingAPageOnADayOffGivesTheFreezeBackAndCountsTheDay() {
        var d = profile()
        DayOffRules.apply(&d, today: "2026-12-23", covers: true)
        DayOffRules.release(&d, today: "2026-12-23")
        XCTAssertNil(d.dayOffCover)
        XCTAssertFalse(d.excusedDays.contains("2026-12-23"))
        XCTAssertEqual(d.streak.lastDay, "2026-12-22")
        XCTAssertEqual(StreakEngine.complete(d.streak, today: "2026-12-23").state.current, 6)
        XCTAssertEqual(FreezeRules.left(inMonth: "2026-12", excused: d.excusedDays), FreezeRules.monthlyAllowance)
    }

    func testADayOffWithoutCoverOnlySilencesReminders() {
        var d = profile()
        DayOffRules.apply(&d, today: "2026-12-23", covers: false)
        XCTAssertEqual(d.dayOff, "2026-12-23")
        XCTAssertNil(d.dayOffCover)
        XCTAssertEqual(d.streak.lastDay, "2026-12-22")
        XCTAssertTrue(d.excusedDays.isEmpty)
    }

    func testAnOldCoverIsForgottenNotUndone() {
        var d = profile()
        DayOffRules.apply(&d, today: "2026-12-23", covers: true)
        DayOffRules.release(&d, today: "2026-12-25")             // two days later
        XCTAssertNil(d.dayOffCover)
        XCTAssertTrue(d.excusedDays.contains("2026-12-23"))
        XCTAssertEqual(d.streak.lastDay, "2026-12-23")
    }

    func testTheCoverSurvivesSaving() throws {
        var d = profile()
        DayOffRules.apply(&d, today: "2026-12-23", covers: true)
        let back = try JSONDecoder().decode(AppData.self, from: JSONEncoder().encode(d))
        XCTAssertEqual(back.dayOffCover, DayOffCover(day: "2026-12-23", previousLastDay: "2026-12-22"))
        XCTAssertNil(try JSONDecoder().decode(AppData.self, from: Data(#"{"points": 1}"#.utf8)).dayOffCover)
    }
}
