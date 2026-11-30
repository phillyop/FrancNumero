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

/// A digit keypad, like the one used for dictation.
struct SceneKeypad: View {
    var onDigit: (Int) -> Void
    var onBackspace: () -> Void

    private let rows: [[String]] = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["", "0", "⌫"]]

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
            }
            .buttonStyle(.plain)
            .accessibilityLabel(key == "⌫" ? "Delete" : key)
        }
    }
}
