import SwiftUI

/// The answer boxes for a phone number: five pairs, filled in order.
struct PairPadView: View {
    let item: SceneItem
    let pad: PadState
    let answer: SceneGrade?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                ForEach(0..<item.answers.count, id: \.self) { slot in
                    box(slot)
                }
            }
            if let answer, !answer.isCorrect {
                VStack(alignment: .leading, spacing: 2) {
                    Text("It was")
                        .font(Typeface.ui(.footnote, weight: .semibold))
                        .foregroundStyle(Palette.inkMuted)
                    Text(item.answers.joined(separator: " "))
                        .font(Typeface.numeral(26, relativeTo: .title2))
                        .foregroundStyle(Palette.pen)
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private func typed(_ slot: Int) -> String {
        pad.entries.indices.contains(slot) ? pad.entries[slot] : ""
    }

    private func box(_ slot: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        let isActive = answer == nil && pad.activeSlot == slot
        let wrong = answer.map { $0.slotOK.indices.contains(slot) && !$0.slotOK[slot] } ?? false
        let right = answer.map { $0.slotOK.indices.contains(slot) && $0.slotOK[slot] } ?? false
        let border: Color = wrong ? Palette.pen : (right ? Palette.leaf : Palette.ink.opacity(isActive ? 0.9 : 0.3))
        return Text(typed(slot).isEmpty ? " " : typed(slot))
            .font(Typeface.numeral(30, relativeTo: .title))
            .foregroundStyle(wrong ? Palette.pen : Palette.ink)
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(Palette.surface, in: shape)
            .overlay(shape.strokeBorder(border, lineWidth: isActive || answer != nil ? 2 : 1.5))
            .overlay(alignment: .topTrailing) {
                if wrong {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Palette.pen)
                        .padding(5)
                }
            }
    }

    private var accessibilityText: String {
        let typedText = (0..<item.answers.count).map { typed($0) }.joined(separator: " ")
        return typedText.trimmingCharacters(in: .whitespaces).isEmpty
            ? "Answer boxes, nothing typed yet"
            : "Typed \(typedText)"
    }
}

/// The answer area for a time: hour box, the letter h, minute box.
struct TimePadView: View {
    @ScaledMetric(relativeTo: .largeTitle) private var boxScale: CGFloat = 1
    let item: SceneItem
    let pad: PadState
    let answer: SceneGrade?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                box(0)
                Text("h")
                    .font(Typeface.numeral(40, relativeTo: .largeTitle))
                    .foregroundStyle(Palette.inkMuted)
                box(1)
                Spacer(minLength: 0)
            }
            if let answer, !answer.isCorrect {
                VStack(alignment: .leading, spacing: 2) {
                    Text("It was")
                        .font(Typeface.ui(.footnote, weight: .semibold))
                        .foregroundStyle(Palette.inkMuted)
                    Text("\(item.answers[0]) h \(item.answers[1])")
                        .font(Typeface.numeral(26, relativeTo: .title2))
                        .foregroundStyle(Palette.pen)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private func typed(_ slot: Int) -> String {
        pad.entries.indices.contains(slot) ? pad.entries[slot] : ""
    }

    private func box(_ slot: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        let isActive = answer == nil && pad.activeSlot == slot
        let wrong = answer.map { $0.slotOK.indices.contains(slot) && !$0.slotOK[slot] } ?? false
        let right = answer.map { $0.slotOK.indices.contains(slot) && $0.slotOK[slot] } ?? false
        let border: Color = wrong ? Palette.pen : (right ? Palette.leaf : Palette.ink.opacity(isActive ? 0.9 : 0.3))
        return Text(typed(slot).isEmpty ? " " : typed(slot))
            .font(Typeface.numeral(44, relativeTo: .largeTitle))
            .foregroundStyle(wrong ? Palette.pen : Palette.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(width: 92 * min(boxScale, 1.6), height: 76 * min(boxScale, 1.6))
            .background(Palette.surface, in: shape)
            .overlay(shape.strokeBorder(border, lineWidth: isActive || answer != nil ? 2 : 1.5))
    }

    private var accessibilityText: String {
        let hour = typed(0)
        let minute = typed(1)
        if hour.isEmpty && minute.isEmpty { return "Time, nothing typed yet" }
        return "Typed hour \(hour), minutes \(minute)"
    }
}

/// A digit keypad, like the one used for dictation. Prices add a comma key.
struct SceneKeypad: View {
    var showsComma = false
    var commaEnabled = true
    var onDigit: (Int) -> Void
    var onBackspace: () -> Void
    var onComma: () -> Void = {}

    private var rows: [[String]] {
        [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], [showsComma ? "," : "", "0", "⌫"]]
    }

    var body: some View {
        VStack(spacing: 10) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 10) {
                    ForEach(row, id: \.self) { key in
                        keyView(key)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func keyView(_ key: String) -> some View {
        if key.isEmpty {
            Color.clear.frame(maxWidth: .infinity, minHeight: 56)
        } else {
            Button {
                if key == "⌫" {
                    onBackspace()
                } else if key == "," {
                    onComma()
                } else if let value = Int(key) {
                    onDigit(value)
                }
            } label: {
                Group {
                    if key == "⌫" {
                        Image(systemName: "delete.left")
                            .font(.title3.weight(.semibold))
                    } else {
                        Text(key)
                            .font(Typeface.numeral(30, relativeTo: .title))
                    }
                }
                .foregroundStyle(Palette.ink)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(Palette.surface, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(Palette.ink.opacity(0.3), lineWidth: 1.5)
                )
                .opacity(key == "," && !commaEnabled ? 0.35 : 1)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(key == "⌫" ? "Delete" : (key == "," ? "Comma" : key))
        }
    }
}

/// The answer area for a price: a till display with euros, a comma, centimes and the € sign.
struct PricePadView: View {
    let item: SceneItem
    let pad: PadState
    let answer: SceneGrade?

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text("TOTAL")
                    .font(Typeface.ui(.caption, weight: .semibold))
                    .tracking(2)
                    .foregroundStyle(Palette.inkMuted)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    field(0, minWidth: 96, placeholder: "–")
                    Text(",")
                        .font(Typeface.numeral(44, relativeTo: .largeTitle))
                        .foregroundStyle(pad.hasComma || answer != nil ? Palette.ink : Palette.ink.opacity(0.3))
                    field(1, minWidth: 60, placeholder: "––")
                    Text("€")
                        .font(Typeface.numeral(36, relativeTo: .title))
                        .foregroundStyle(Palette.inkMuted)
                    Spacer(minLength: 0)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(Palette.surface, in: shape)
            .overlay(shape.strokeBorder(Palette.ink.opacity(0.3), lineWidth: 1.5))

            if let answer, !answer.isCorrect {
                VStack(alignment: .leading, spacing: 2) {
                    Text("It was")
                        .font(Typeface.ui(.footnote, weight: .semibold))
                        .foregroundStyle(Palette.inkMuted)
                    Text("\(item.answers[0]),\(item.answers[1]) €")
                        .font(Typeface.numeral(26, relativeTo: .title2))
                        .foregroundStyle(Palette.pen)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private func field(_ slot: Int, minWidth: CGFloat, placeholder: String) -> some View {
        let graded = answer != nil
        let shown = graded ? pad.values[slot] : pad.entries[slot]
        let active = !graded && ((slot == 0 && !pad.hasComma) || (slot == 1 && pad.hasComma))
        let wrong = answer.map { $0.slotOK.indices.contains(slot) && !$0.slotOK[slot] } ?? false
        let right = answer.map { $0.slotOK.indices.contains(slot) && $0.slotOK[slot] } ?? false
        let rule: Color = wrong ? Palette.pen : (right ? Palette.leaf : Palette.ink.opacity(active ? 0.9 : 0.3))
        return VStack(spacing: 4) {
            Text(shown.isEmpty ? placeholder : shown)
                .font(Typeface.numeral(44, relativeTo: .largeTitle))
                .foregroundStyle(shown.isEmpty ? Palette.ink.opacity(0.25) : (wrong ? Palette.pen : Palette.ink))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(minWidth: minWidth, alignment: .trailing)
            Rectangle()
                .fill(rule)
                .frame(height: active || graded ? 2.5 : 1.5)
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private var accessibilityText: String {
        if pad.entries[0].isEmpty { return "Price, nothing typed yet" }
        let cents = pad.hasComma ? " comma \(pad.entries[1])" : ""
        return "Typed \(pad.entries[0])\(cents) euros"
    }
}

/// The date pad: a day box, the month tapped from its name, and (when the year is said) a year box.
struct DatePadView: View {
    @ScaledMetric(relativeTo: .largeTitle) private var boxScale: CGFloat = 1
    let item: SceneItem
    let pad: PadState
    let answer: SceneGrade?
    var onMonth: (Int) -> Void

    private var hasYear: Bool { pad.entries.count > 2 }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .bottom, spacing: 8) {
                labelled("jour", box(0, width: 72))
                labelled("mois", monthBox)
                if hasYear { labelled("année", box(2, width: 120)) }
            }
            if answer == nil {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 8)], spacing: 8) {
                    ForEach(1...12, id: \.self) { month in
                        let selected = pad.entries[1] == String(format: "%02ld", month)
                        Button {
                            onMonth(month)
                        } label: {
                            Text(LargeNumber.months[month - 1])
                                .font(Typeface.serif(.callout, weight: selected ? .bold : .regular))
                                .foregroundStyle(selected ? Palette.paper : Palette.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .frame(maxWidth: .infinity, minHeight: 40)
                                .background(selected ? Palette.ink : Palette.surface,
                                            in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(Palette.ink.opacity(0.3), lineWidth: 1))
                        }
                        .accessibilityLabel(LargeNumber.months[month - 1])
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            }
            if let answer, !answer.isCorrect {
                VStack(alignment: .leading, spacing: 2) {
                    Text("It was")
                        .font(Typeface.ui(.footnote, weight: .semibold))
                        .foregroundStyle(Palette.inkMuted)
                    Text(correctText)
                        .font(Typeface.numeral(26, relativeTo: .title2))
                        .foregroundStyle(Palette.pen)
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var correctText: String {
        let month = Int(item.answers[1]).map { LargeNumber.months[$0 - 1] } ?? item.answers[1]
        return ([item.answers[0], month] + item.answers.dropFirst(2)).joined(separator: " ")
    }

    private func labelled<V: View>(_ title: String, _ content: V) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(Typeface.ui(.caption2, weight: .semibold))
                .foregroundStyle(Palette.inkMuted)
            content
        }
    }

    private func typed(_ slot: Int) -> String {
        pad.entries.indices.contains(slot) ? pad.entries[slot] : ""
    }

    private func border(_ slot: Int) -> (color: Color, width: CGFloat, wrong: Bool) {
        let isActive = answer == nil && pad.activeSlot == slot
        let wrong = answer.map { $0.slotOK.indices.contains(slot) && !$0.slotOK[slot] } ?? false
        let right = answer.map { $0.slotOK.indices.contains(slot) && $0.slotOK[slot] } ?? false
        let color: Color = wrong ? Palette.pen : (right ? Palette.leaf : Palette.ink.opacity(isActive ? 0.9 : 0.3))
        return (color, isActive || answer != nil ? 2 : 1.5, wrong)
    }

    private func box(_ slot: Int, width: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        let style = border(slot)
        return Text(typed(slot).isEmpty ? " " : typed(slot))
            .font(Typeface.numeral(36, relativeTo: .largeTitle))
            .foregroundStyle(style.wrong ? Palette.pen : Palette.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(width: width * min(boxScale, 1.5), height: 64 * min(boxScale, 1.5))
            .background(Palette.surface, in: shape)
            .overlay(shape.strokeBorder(style.color, lineWidth: style.width))
            .accessibilityLabel(slot == 0 ? "Day" : "Year")
            .accessibilityValue(typed(slot).isEmpty ? "empty" : typed(slot))
    }

    private var monthBox: some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        let style = border(1)
        let name = Int(typed(1)).map { LargeNumber.months[$0 - 1] } ?? " "
        return Text(name)
            .font(Typeface.serif(.title3))
            .foregroundStyle(style.wrong ? Palette.pen : Palette.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity, minHeight: 64 * min(boxScale, 1.5))
            .background(Palette.surface, in: shape)
            .overlay(shape.strokeBorder(style.color, lineWidth: style.width))
            .accessibilityLabel("Month")
            .accessibilityValue(name == " " ? "not chosen" : name)
    }
}
