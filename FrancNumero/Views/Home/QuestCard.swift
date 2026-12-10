import SwiftUI

/// The day's optional homework: one quest that changes every day. It never touches the streak.
struct QuestCard: View {
    let quest: QuestRecord
    let startTitle: String
    let stampDate: String
    var onStart: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Hairline()
            HStack(alignment: .firstTextBaseline) {
                Text("Devoir du jour")
                    .font(Typeface.hand(30, relativeTo: .title2))
                    .foregroundStyle(Palette.pen)
                Spacer()
                Text("optional")
                    .font(Typeface.ui(.caption, weight: .semibold))
                    .foregroundStyle(Palette.inkMuted)
            }
            .padding(.top, 6)

            if quest.isDone {
                doneBody
            } else {
                activeBody
            }
        }
    }

    // MARK: Not done yet

    private var activeBody: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(quest.task)
                .font(Typeface.serif(.body))
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)

            progress

            Button(action: onStart) {
                Text(startTitle)
            }
            .buttonStyle(InkButtonStyle(kind: .secondary))

            Text("Worth \(QuestRules.rewardPoints) bons points. It never affects your run.")
                .font(Typeface.ui(.footnote))
                .foregroundStyle(Palette.inkMuted)
        }
    }

    @ViewBuilder
    private var progress: some View {
        if quest.kind == .weakNumbers {
            HStack(spacing: 10) {
                ForEach(quest.numbers, id: \.self) { number in
                    numberChip(number, got: quest.hit.contains(number))
                }
            }
        } else if quest.target > 3 {
            VStack(alignment: .leading, spacing: 6) {
                InkProgressBar(value: quest.fraction, tint: Palette.pen)
                Text("\(quest.progress) of \(quest.target)")
                    .font(Typeface.ui(.footnote))
                    .foregroundStyle(Palette.inkMuted)
            }
        } else if quest.target > 1 {
            HStack(spacing: 10) {
                ForEach(0..<quest.target, id: \.self) { step in
                    stampDot(filled: step < quest.progress)
                }
            }
        }
    }

    private func numberChip(_ number: Int, got: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        return HStack(spacing: 6) {
            Text("\(number)")
                .font(Typeface.numeral(26, relativeTo: .title3))
                .foregroundStyle(got ? Palette.inkMuted : Palette.ink)
            if got {
                Image(systemName: "checkmark")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(Palette.pen)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Palette.surface, in: shape)
        .overlay(shape.strokeBorder(got ? Palette.pen : Palette.ink.opacity(0.3), lineWidth: got ? 2 : 1.5))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(got ? "\(number), done" : "\(number), not yet")
    }

    private func stampDot(filled: Bool) -> some View {
        ZStack {
            Circle()
                .strokeBorder(
                    filled ? Palette.pen : Palette.ink.opacity(0.25),
                    style: StrokeStyle(lineWidth: filled ? 2.5 : 1.5, dash: filled ? [] : [3, 3])
                )
            if filled {
                Image(systemName: "checkmark")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(Palette.pen)
            }
        }
        .frame(width: 32, height: 32)
    }

    // MARK: Done

    private var doneBody: some View {
        HStack(spacing: 18) {
            DateStamp(word: "Fait", date: stampDate)
            VStack(alignment: .leading, spacing: 4) {
                Text("Devoir accompli.")
                    .font(Typeface.numeral(24, relativeTo: .title3))
                    .foregroundStyle(Palette.ink)
                Text("+\(QuestRules.rewardPoints) bons points. A new one tomorrow.")
                    .font(Typeface.ui(.subheadline))
                    .foregroundStyle(Palette.inkMuted)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
