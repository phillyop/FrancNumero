import Foundation

/// French number words for any whole number up to 10^18, plus the small helpers the real-life
/// scenes need: phone-number pairs, months, and feminine forms for hours and minutes.
///
/// Spelling follows the traditional rules the rest of the app uses: "cent" and "vingt" take an s
/// when they end the number or sit before a million or milliard, but never before "mille"
/// (deux cents, deux cent un, deux cent mille, deux cents millions).
enum LargeNumber {
    private static let units = [
        "zéro", "un", "deux", "trois", "quatre", "cinq", "six", "sept", "huit", "neuf",
        "dix", "onze", "douze", "treize", "quatorze", "quinze", "seize"
    ]
    private static let tens = ["", "", "vingt", "trente", "quarante", "cinquante", "soixante"]
    private static let scales = ["", "mille", "million", "milliard", "billion", "billiard", "trillion"]

    static func words(for n: Int) -> String {
        if n <= 0 { return "zéro" }
        var groups: [Int] = []
        var rest = n
        while rest > 0 {
            groups.append(rest % 1000)
            rest /= 1000
        }
        var parts: [String] = []
        for index in stride(from: groups.count - 1, through: 0, by: -1) {
            let group = groups[index]
            if group == 0 { continue }
            if index == 0 {
                parts.append(belowThousand(group, plural: true))
            } else if index == 1 {
                parts.append(group == 1 ? "mille" : belowThousand(group, plural: false) + " mille")
            } else {
                let name = scales[min(index, scales.count - 1)]
                parts.append(belowThousand(group, plural: true) + " " + name + (group > 1 ? "s" : ""))
            }
        }
        return parts.joined(separator: " ")
    }

    private static func belowHundred(_ n: Int, final: Bool) -> String {
        if n <= 16 { return units[n] }
        if n <= 19 { return "dix-" + units[n - 10] }
        if n == 80 { return final ? "quatre-vingts" : "quatre-vingt" }
        if n > 80 { return "quatre-vingt-" + belowHundred(n - 80, final: final) }
        if n >= 70 {
            let rest = n - 60
            return rest == 11 ? "soixante et onze" : "soixante-" + belowHundred(rest, final: final)
        }
        let ten = tens[n / 10]
        let unit = n % 10
        if unit == 0 { return ten }
        if unit == 1 { return ten + " et un" }
        return ten + "-" + units[unit]
    }

    private static func belowThousand(_ n: Int, plural: Bool) -> String {
        let hundreds = n / 100
        let rest = n % 100
        if hundreds == 0 { return belowHundred(rest, final: plural) }
        var parts: [String] = []
        if hundreds == 1 {
            parts.append("cent")
        } else {
            parts.append(units[hundreds] + " cent" + ((rest == 0 && plural) ? "s" : ""))
        }
        if rest > 0 { parts.append(belowHundred(rest, final: plural)) }
        return parts.joined(separator: " ")
    }

    // MARK: Helpers for the scenes

    /// Two digits the way French reads a phone number: 06 is "zéro six", 12 is "douze".
    static func pairWords(_ pair: Int) -> String {
        pair < 10 ? "zéro " + units[max(0, pair)] : words(for: pair)
    }

    /// "un" becomes "une", "vingt et un" becomes "vingt et une" (for heures and minutes).
    static func feminine(_ words: String) -> String {
        if words == "un" { return "une" }
        if words.hasSuffix(" et un") { return String(words.dropLast(2)) + "une" }
        return words
    }

    static let months = [
        "janvier", "février", "mars", "avril", "mai", "juin",
        "juillet", "août", "septembre", "octobre", "novembre", "décembre"
    ]

    /// The first of the month is "premier"; every other day is a plain number.
    static func dayWords(_ day: Int) -> String {
        day == 1 ? "premier" : words(for: day)
    }
}
