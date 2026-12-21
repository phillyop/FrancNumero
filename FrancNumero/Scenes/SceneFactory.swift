import Foundation

/// Builds the items for a round. Everything here is pure, so it can be tested with a seeded
/// random generator.
enum SceneFactory {
    /// What the generator needs to know about the learner.
    struct Context {
        /// The highest number the learner has unlocked. Pairs never go above it.
        var limit: Int
        /// How much to favour a number: higher for numbers the learner is weak on.
        var weight: (Int) -> Double
        /// The speed (1 Lent, 2 Normal, 3 Rapide). Dates add the year from Normal.
        var tier: Int
        /// The current year, so dates "soon" and passport expiries stay in the future.
        var year: Int

        init(limit: Int, weight: @escaping (Int) -> Double = { _ in 1 }, tier: Int = 1,
             year: Int = Calendar.current.component(.year, from: Date())) {
            self.limit = limit
            self.weight = weight
            self.tier = tier
            self.year = year
        }
    }

    static let itemsPerRound = 5

    static func items(kind: SceneKind, context: Context) -> [SceneItem] {
        var rng = SystemRandomNumberGenerator()
        return items(kind: kind, context: context, using: &rng)
    }

    static func items<G: RandomNumberGenerator>(kind: SceneKind, context: Context, using rng: inout G) -> [SceneItem] {
        switch kind {
        case .phone: return PhoneScene.items(context: context, using: &rng)
        case .price: return PriceScene.items(context: context, using: &rng)
        case .time: return TimeScene.items(context: context, using: &rng)
        case .date: return DateScene.items(context: context, using: &rng)
        }
    }

    /// Splits a sentence around its number so "Pardon ?" can say it a piece at a time:
    /// the lead-in, each piece of the number, then whatever follows.
    static func parts(frame: String, marker: String, pieces: [String]) -> [String] {
        let halves = frame.components(separatedBy: marker)
        let before = halves.first ?? ""
        let after = halves.count > 1 ? halves[1] : ""
        return ([before] + pieces + [after])
            .map { text in
                String(text.drop(while: { $0.isWhitespace || $0.isPunctuation }))
                    .trimmingCharacters(in: .whitespaces)
            }
            .filter { part in part.contains(where: { $0.isLetter }) }
    }

    /// Picks one value, favouring heavier weights.
    static func pick<G: RandomNumberGenerator>(from pool: [Int], weight: (Int) -> Double, using rng: inout G) -> Int {
        let weights = pool.map { max(0.01, weight($0)) }
        let total = weights.reduce(0, +)
        var roll = Double.random(in: 0..<total, using: &rng)
        for (value, w) in zip(pool, weights) {
            roll -= w
            if roll < 0 { return value }
        }
        return pool[pool.count - 1]
    }
}

// MARK: - Au téléphone

/// French phone numbers are ten digits said in five pairs: 06 12 34 56 78 is "zéro six, douze,
/// trente-quatre, cinquante-six, soixante-dix-huit". That is why the 70s, 80s and 90s matter so much.
enum PhoneScene {
    struct Frame {
        /// What the person says. `{n}` is replaced by the number.
        let french: String
        let context: String
        /// Mobiles start 06 or 07, landlines 01 to 05 (or 09).
        let mobile: Bool
    }

    static let frames: [Frame] = [
        Frame(french: "Alors, mon portable, c’est le {n}.",
              context: "A new colleague gives you their mobile number.", mobile: true),
        Frame(french: "Notez bien : {n}.",
              context: "Your host family gives you a mobile number to call if you’re late.", mobile: true),
        Frame(french: "Voilà, c’est le {n}. Vous avez bien noté ?",
              context: "Someone you just met gives you her number.", mobile: true),
        Frame(french: "Vous pouvez nous rappeler au {n}.",
              context: "The doctor’s surgery gives you the number to call back.", mobile: false),
        Frame(french: "Notez le numéro du garage : {n}.",
              context: "The garage asks you to call them about your car.", mobile: false),
        Frame(french: "Pour réserver, appelez le {n}.",
              context: "A restaurant tells you how to book a table.", mobile: false)
    ]

    static let mobilePrefixes = [6, 7]
    static let landlinePrefixes = [1, 2, 3, 4, 5, 9]

    static func items<G: RandomNumberGenerator>(context: SceneFactory.Context, using rng: inout G) -> [SceneItem] {
        let top = min(99, max(context.limit, 19))
        let pool = Array(0...top)
        let order = frames.shuffled(using: &rng)

        return (0..<SceneFactory.itemsPerRound).map { (i: Int) -> SceneItem in
            let frame = order[i % order.count]
            let prefixes = frame.mobile ? mobilePrefixes : landlinePrefixes
            var pairs = [prefixes[Int.random(in: 0..<prefixes.count, using: &rng)]]
            while pairs.count < 5 {
                let available = pool.filter { !pairs.contains($0) }
                pairs.append(SceneFactory.pick(from: available, weight: context.weight, using: &rng))
            }
            return item(frame: frame, pairs: pairs)
        }
    }

    static func item(frame: Frame, pairs: [Int]) -> SceneItem {
        let answers = pairs.map { String(format: "%02ld", $0) }
        let words = pairs.map { LargeNumber.pairWords($0) }
        let spoken = frame.french.replacingOccurrences(of: "{n}", with: words.joined(separator: ", "))
        let chunks = zip(answers, words).map { SceneChunk(text: $0.0, words: $0.1) }
        let numbers: [Int?] = pairs.map { $0 >= 10 ? $0 : nil }
        return SceneItem(kind: .phone, context: frame.context, spoken: spoken,
                         answers: answers, chunks: chunks, numbers: numbers,
                         layout: .slots(answers.map { $0.count }),
                         parts: SceneFactory.parts(frame: frame.french, marker: "{n}", pieces: words))
    }
}

// MARK: - À la caisse

/// Prices are said as euros then centimes with no word for the centimes: 12,50 € is "douze euros
/// cinquante", 2,05 € is "deux euros cinq", 1,10 € is "un euro dix". Rents and train fares run into the
/// hundreds, which is where the number engine in `LargeNumber` comes in.
enum PriceScene {
    struct Frame {
        /// What the person says. `{p}` is replaced by the price.
        let french: String
        let context: String
        let euros: ClosedRange<Int>
        /// Rents and train fares need hundreds, so they wait until all of 0 to 100 is unlocked.
        let hundreds: Bool
    }

    static let frames: [Frame] = [
        Frame(french: "Une baguette, ça fait {p}.",
              context: "At the bakery, you ask the price of a baguette.", euros: 1...2, hundreds: false),
        Frame(french: "Un café, c’est {p}.",
              context: "At a café, the waiter tells you the price of a coffee.", euros: 1...4, hundreds: false),
        Frame(french: "Ça vous fait {p}, s’il vous plaît.",
              context: "At the supermarket till, the cashier tells you your total.", euros: 3...49, hundreds: false),
        Frame(french: "Le menu du jour est à {p}.",
              context: "A restaurant tells you the price of the set lunch.", euros: 12...29, hundreds: false),
        Frame(french: "Ce livre coûte {p}.",
              context: "In a bookshop, the assistant tells you the price of a book.", euros: 7...29, hundreds: false),
        Frame(french: "Ce pull, c’est {p}.",
              context: "In a clothes shop, you ask the price of a jumper.", euros: 25...99, hundreds: false),
        Frame(french: "L’addition, ça fait {p}.",
              context: "At the end of a meal, the waiter brings the bill.", euros: 20...99, hundreds: false),
        Frame(french: "Le loyer, c’est {p} par mois.",
              context: "An estate agent tells you the monthly rent for a flat.", euros: 450...1200, hundreds: true),
        Frame(french: "Le billet de train coûte {p}.",
              context: "At the station, you ask how much the train ticket costs.", euros: 105...190, hundreds: true)
    ]

    /// Centimes as they really appear on price tags. Zero means "whole euros".
    static let centsPool = [0, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55, 60, 65, 70, 75, 80, 85, 90, 95, 99]

    static func items<G: RandomNumberGenerator>(context: SceneFactory.Context, using rng: inout G) -> [SceneItem] {
        let hundredsOpen = context.limit >= 100
        let top = min(99, max(context.limit, 19))

        let everyday = frames.filter { !$0.hundreds && $0.euros.lowerBound <= top }
        let big = hundredsOpen ? frames.filter { $0.hundreds } : []

        // Once hundreds are open, every round has one rent or train fare in it.
        var chosen: [Frame] = []
        if let one = big.shuffled(using: &rng).first { chosen.append(one) }
        let needed = SceneFactory.itemsPerRound - chosen.count
        chosen += everyday.shuffled(using: &rng).prefix(needed)
        while chosen.count < SceneFactory.itemsPerRound {
            chosen.append(everyday[chosen.count % everyday.count])
        }
        chosen.shuffle(using: &rng)

        return chosen.map { (frame: Frame) -> SceneItem in
            let lower = frame.euros.lowerBound
            let upper = frame.hundreds ? frame.euros.upperBound : min(frame.euros.upperBound, top)
            var eurosPool = Array(lower...max(lower, upper))
            if frame.hundreds { eurosPool = eurosPool.filter { $0 % 5 == 0 } }
            let euros = SceneFactory.pick(from: eurosPool, weight: context.weight, using: &rng)

            var cents = 0
            if !frame.hundreds {
                let pool = centsPool.filter { $0 <= top }
                cents = SceneFactory.pick(from: pool, weight: { $0 == 0 ? 4 : context.weight($0) }, using: &rng)
            }
            return item(frame: frame, euros: euros, cents: cents)
        }
    }

    static func item(frame: Frame, euros: Int, cents: Int) -> SceneItem {
        let eurosWords = euros == 1 ? "un euro" : "\(LargeNumber.words(for: euros)) euros"
        let centsWords: String? = cents > 0 ? LargeNumber.words(for: cents) : nil
        let said = [eurosWords, centsWords].compactMap { $0 }.joined(separator: " ")
        let spoken = frame.french.replacingOccurrences(of: "{p}", with: said)

        var chunks = [SceneChunk(text: "\(euros) €", words: eurosWords)]
        if let centsWords {
            chunks.append(SceneChunk(text: String(format: ",%02ld", cents), words: centsWords))
        }

        let eurosNumber: Int? = (10...100).contains(euros) ? euros : nil
        let centsNumber: Int? = cents >= 10 ? cents : nil

        return SceneItem(kind: .price, context: frame.context, spoken: spoken,
                         answers: [String(euros), String(format: "%02ld", cents)],
                         chunks: chunks, numbers: [eurosNumber, centsNumber],
                         layout: .price(maxEuros: frame.hundreds ? 4 : 2),
                         parts: SceneFactory.parts(frame: frame.french, marker: "{p}",
                                                   pieces: [eurosWords, centsWords].compactMap { $0 }))
    }
}

// MARK: - L’heure

/// Times are said on the 24-hour clock with "heures" and no word for the minutes: 15:35 is "quinze heures
/// trente-cinq". Heures and minutes are feminine, so 1:21 is "une heure vingt et une" and 21:00 is
/// "vingt et une heures". Midnight on this clock is "zéro heure".
enum TimeScene {
    enum Minutes {
        /// Any minute, as on a train or flight board.
        case any
        /// Multiples of five: films, appointments, meetings.
        case fives
        /// On the hour, quarter past, half past, quarter to: shops and restaurants.
        case quarters

        var pool: [Int] {
            switch self {
            case .any: return Array(0...59)
            case .fives: return Array(stride(from: 0, through: 55, by: 5))
            case .quarters: return [0, 15, 30, 45]
            }
        }
    }

    struct Frame {
        /// What the person says. `{t}` is replaced by the time.
        let french: String
        let context: String
        let hours: [Int]
        let minutes: Minutes
    }

    static let frames: [Frame] = [
        Frame(french: "Le train pour Lyon part à {t}.",
              context: "At the station, the board shows when your train leaves.",
              hours: Array(5...23), minutes: .any),
        Frame(french: "Le film commence à {t}.",
              context: "At the cinema, you ask when the film starts.",
              hours: Array(14...22), minutes: .fives),
        Frame(french: "Le magasin ouvre à {t}.",
              context: "A shop assistant tells you when the shop opens.",
              hours: [8, 9, 10], minutes: .quarters),
        Frame(french: "Le docteur peut vous recevoir à {t}.",
              context: "The surgery offers you an appointment.",
              hours: Array(8...18), minutes: .fives),
        Frame(french: "Le dernier métro passe à {t}.",
              context: "A station announcement gives the time of the last metro.",
              hours: [22, 23, 0], minutes: .any),
        Frame(french: "Le vol part à {t}.",
              context: "At the airport, you check when your flight leaves.",
              hours: Array(6...22), minutes: .any),
        Frame(french: "On se retrouve à {t}, devant la gare.",
              context: "A friend suggests where and when to meet.",
              hours: Array(9...20), minutes: .fives),
        Frame(french: "Le restaurant ferme à {t}.",
              context: "The waiter tells you when the restaurant closes.",
              hours: [21, 22, 23, 0], minutes: .quarters)
    ]

    static func items<G: RandomNumberGenerator>(context: SceneFactory.Context, using rng: inout G) -> [SceneItem] {
        let top = min(59, max(context.limit, 19))
        let hourCap = min(23, top)

        // A frame is usable once at least one of its hours (other than midnight alone) is unlocked.
        let usable = frames.filter { frame in frame.hours.contains(where: { $0 >= 1 && $0 <= hourCap }) }
        var chosen = Array(usable.shuffled(using: &rng).prefix(SceneFactory.itemsPerRound))
        while chosen.count < SceneFactory.itemsPerRound {
            chosen.append(usable[chosen.count % usable.count])
        }

        return chosen.map { (frame: Frame) -> SceneItem in
            let hours = frame.hours.filter { $0 <= hourCap }
            let hour = SceneFactory.pick(from: hours, weight: context.weight, using: &rng)
            let pool = frame.minutes.pool.filter { $0 <= top }
            let minute = SceneFactory.pick(from: pool, weight: { $0 == 0 ? 2 : context.weight($0) }, using: &rng)
            return item(frame: frame, hour: hour, minute: minute)
        }
    }

    static func item(frame: Frame, hour: Int, minute: Int) -> SceneItem {
        let hourWords: String
        switch hour {
        case 0: hourWords = "zéro heure"
        case 1: hourWords = "une heure"
        default: hourWords = "\(LargeNumber.feminine(LargeNumber.words(for: hour))) heures"
        }
        let minuteWords: String? = minute > 0 ? LargeNumber.feminine(LargeNumber.words(for: minute)) : nil
        let pieces = [hourWords, minuteWords].compactMap { $0 }
        let spoken = frame.french.replacingOccurrences(of: "{t}", with: pieces.joined(separator: " "))

        var chunks = [SceneChunk(text: String(format: "%02ld h", hour), words: hourWords)]
        if let minuteWords {
            chunks.append(SceneChunk(text: String(format: "%02ld", minute), words: minuteWords))
        }

        let hourNumber: Int? = hour >= 10 ? hour : nil
        let minuteNumber: Int? = minute >= 10 ? minute : nil

        return SceneItem(kind: .time, context: frame.context, spoken: spoken,
                         answers: [String(format: "%02ld", hour), String(format: "%02ld", minute)],
                         chunks: chunks, numbers: [hourNumber, minuteNumber],
                         layout: .slots([2, 2]),
                         parts: SceneFactory.parts(frame: frame.french, marker: "{t}", pieces: pieces))
    }
}

// MARK: - Dates

enum DateScene {
    /// Which years a sentence can carry.
    enum Years {
        case none, birth, soon, expiry

        func range(thisYear: Int, wide: Bool) -> ClosedRange<Int> {
            switch self {
            case .none: return thisYear...thisYear
            case .birth: return wide ? 1930...(thisYear - 5) : 1960...(thisYear - 18)
            case .soon: return wide ? (thisYear - 1)...(thisYear + 5) : thisYear...(thisYear + 2)
            case .expiry: return (thisYear + 1)...(thisYear + (wide ? 20 : 9))
            }
        }
    }

    struct Frame {
        let french: String
        let context: String
        let years: Years
        /// For fixed dates (holidays, the start of school): the (day, month) choices. Empty otherwise.
        var fixed: [(day: Int, month: Int)] = []
    }

    static let frames: [Frame] = [
        Frame(french: "Mon anniversaire, c’est {d}.",
              context: "A new friend tells you when their birthday is.", years: .none),
        Frame(french: "Ma date de naissance, c’est {d}.",
              context: "At the town hall, someone reads out a date of birth to be checked.", years: .birth),
        Frame(french: "Le train part {d}.",
              context: "At the station, you ask when your train leaves.", years: .none),
        Frame(french: "Votre rendez-vous est {d}.",
              context: "The dentist’s receptionist confirms your appointment.", years: .soon),
        Frame(french: "Vous arrivez {d}, c’est bien ça ?",
              context: "The hotel checks the date of your booking.", years: .soon),
        Frame(french: "Votre passeport expire {d}.",
              context: "At the passport office, the officer reads out the expiry date.", years: .expiry),
        Frame(french: "Le concert a lieu {d}.",
              context: "You ask when the concert you want to see takes place.", years: .soon),
        Frame(french: "La rentrée est {d}.",
              context: "A neighbour tells you when school starts again.", years: .none,
              fixed: [(1, 9), (2, 9), (3, 9), (4, 9)]),
        Frame(french: "Chez nous, la fête nationale, c’est {d}.",
              context: "A friend explains France’s national day.", years: .none, fixed: [(14, 7)]),
        Frame(french: "Noël, c’est {d}.",
              context: "A child tells you when Christmas is.", years: .none, fixed: [(25, 12)]),
        Frame(french: "Le jour de l’An, c’est {d}.",
              context: "A friend tells you the date of New Year’s Day.", years: .none, fixed: [(1, 1)]),
        Frame(french: "La fête du travail, c’est {d}.",
              context: "A colleague mentions the public holiday in spring.", years: .none, fixed: [(1, 5)]),
        Frame(french: "L’armistice, c’est {d}.",
              context: "A teacher reminds the class of the November holiday.", years: .none, fixed: [(11, 11)])
    ]

    static func isLeap(_ year: Int) -> Bool { (year % 4 == 0 && year % 100 != 0) || year % 400 == 0 }

    static func daysIn(month: Int, year: Int) -> Int {
        switch month {
        case 2: return isLeap(year) ? 29 : 28
        case 4, 6, 9, 11: return 30
        default: return 31
        }
    }

    static func items<G: RandomNumberGenerator>(context: SceneFactory.Context, using rng: inout G) -> [SceneItem] {
        let limit = max(context.limit, 19)
        let ordinary = frames.filter { $0.fixed.isEmpty }
        let fixed = frames.filter { frame in frame.fixed.contains { $0.day <= limit } }

        // Four everyday situations and one fixed date (a holiday, the start of school).
        var chosen = Array(ordinary.shuffled(using: &rng).prefix(SceneFactory.itemsPerRound - 1))
        if let holiday = fixed.shuffled(using: &rng).first { chosen.append(holiday) }
        while chosen.count < SceneFactory.itemsPerRound { chosen.append(ordinary[chosen.count % ordinary.count]) }
        chosen.shuffle(using: &rng)

        let yearsAreSaid = context.tier >= 2 && context.limit >= 100
        return chosen.map { (frame: Frame) -> SceneItem in
            if !frame.fixed.isEmpty {
                let options = frame.fixed.filter { $0.day <= limit }
                let pick = options[Int.random(in: 0..<options.count, using: &rng)]
                return item(frame: frame, day: pick.day, month: pick.month, year: nil)
            }
            let year: Int? = yearsAreSaid && frame.years != .none
                ? Int.random(in: frame.years.range(thisYear: context.year, wide: context.tier >= 3), using: &rng)
                : nil
            let month = Int.random(in: 1...12, using: &rng)
            // Without a year, 29 February is allowed: someone born on a leap day says it.
            let top = min(daysIn(month: month, year: year ?? 2024), limit)
            let day = SceneFactory.pick(from: Array(1...top), weight: context.weight, using: &rng)
            return item(frame: frame, day: day, month: month, year: year)
        }
    }

    static func item(frame: Frame, day: Int, month: Int, year: Int?) -> SceneItem {
        let dayWords = "le " + LargeNumber.dayWords(day)
        let monthWords = LargeNumber.months[month - 1]
        var pieces = [dayWords, monthWords]
        var chunks = [SceneChunk(text: String(format: "%02ld", day), words: dayWords),
                      SceneChunk(text: String(format: "%02ld", month), words: monthWords)]
        var answers = [String(format: "%02ld", day), String(format: "%02ld", month)]
        var numbers: [Int?] = [day >= 10 ? day : nil, nil]
        if let year {
            let yearWords = LargeNumber.words(for: year)
            pieces.append(yearWords)
            chunks.append(SceneChunk(text: String(year), words: yearWords))
            answers.append(String(year))
            // The last two digits are said as a number from 0 to 99, so they feed the mastery chart.
            numbers.append(year % 100 >= 10 ? year % 100 : nil)
        }
        let spoken = frame.french.replacingOccurrences(of: "{d}", with: pieces.joined(separator: " "))
        return SceneItem(kind: .date, context: frame.context, spoken: spoken, answers: answers,
                         chunks: chunks, numbers: numbers, layout: .date(year: year != nil),
                         parts: SceneFactory.parts(frame: frame.french, marker: "{d}", pieces: pieces))
    }
}
