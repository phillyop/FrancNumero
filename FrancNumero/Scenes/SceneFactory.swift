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

        init(limit: Int, weight: @escaping (Int) -> Double = { _ in 1 }) {
            self.limit = limit
            self.weight = weight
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
