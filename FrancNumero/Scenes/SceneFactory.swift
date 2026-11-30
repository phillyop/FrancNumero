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
        }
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
                         answers: answers, chunks: chunks, numbers: numbers)
    }
}
