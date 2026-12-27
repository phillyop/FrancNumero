import SwiftUI

/// The virtual class: last week's table, the teacher's remark and your place week by week.
/// The classmates are imaginary, and the screen says so.
struct ClassView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var selected: String?
    @ScaledMetric(relativeTo: .body) private var avatar: CGFloat = 34

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let last = store.lastClassWeek {
                        header(last)
                        ForEach(ClassmateRules.table(you: last.bulletin, result: last.result)) { row in
                            rowView(row, rank: rank(of: row, in: last))
                        }
                        history
                    } else {
                        Text("Your class appears after your first bulletin, on a Monday.")
                            .font(Typeface.ui(.body))
                            .foregroundStyle(Palette.inkMuted)
                    }
                    Text("The classmates are imaginary. Nothing here leaves your phone, and you can hide the class in Settings.")
                        .font(Typeface.ui(.footnote))
                        .foregroundStyle(Palette.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 16)
            }
            .background(Palette.paper)
            .navigationTitle("La classe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private func header(_ last: (bulletin: Bulletin, result: ClassWeekResult)) -> some View {
        let remark = ClassmateRules.teacherRemark(average: ClassmateRules.average(of: last.bulletin, in: last.result))
        return VStack(alignment: .leading, spacing: 4) {
            Text("Classe de \(last.result.key)")
                .font(Typeface.serif(.title2, weight: .semibold))
                .foregroundStyle(Palette.ink)
            Text(remark.french)
                .font(Typeface.hand(26, relativeTo: .title2))
                .foregroundStyle(Palette.pen)
            Text("\(remark.english) Mme Rousseau, imaginary teacher.")
                .font(Typeface.ui(.footnote))
                .foregroundStyle(Palette.inkMuted)
        }
    }

    private func rank(of row: ClassRow, in last: (bulletin: Bulletin, result: ClassWeekResult)) -> Int {
        1 + ClassmateRules.table(you: last.bulletin, result: last.result).filter { $0.grade > row.grade }.count
    }

    private func rowView(_ row: ClassRow, rank: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Button {
                selected = selected == row.id ? nil : row.id
            } label: {
                HStack(spacing: 12) {
                    Text("\(rank)")
                        .font(Typeface.numeral(24, relativeTo: .title2))
                        .foregroundStyle(Palette.inkMuted)
                        .frame(minWidth: 28)
                    Text(String(row.name.prefix(1)))
                        .font(Typeface.serif(.callout, weight: .bold))
                        .foregroundStyle(Palette.paper)
                        .frame(width: min(avatar, 56), height: min(avatar, 56))
                        .background(row.isYou ? Palette.pen : Palette.ink.opacity(0.55), in: Circle())
                    Text(row.name)
                        .font(Typeface.serif(.body, weight: row.isYou ? .bold : .regular))
                        .foregroundStyle(Palette.ink)
                    Spacer()
                    Text("\(row.grade)/20")
                        .font(Typeface.numeral(24, relativeTo: .title2))
                        .foregroundStyle(row.isYou ? Palette.pen : Palette.ink)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(rank). \(row.name), \(row.grade) out of 20")
            .accessibilityHint("Shows how the week was marked")

            if selected == row.id {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(row.pages) of \(row.days) days, \(row.quests) \(row.quests == 1 ? "quest" : "quests"), \(row.test.map { "test \($0)/10" } ?? "test missed")")
                        .font(Typeface.ui(.footnote))
                        .foregroundStyle(Palette.ink)
                    if let note = row.note {
                        Text(note)
                            .font(Typeface.ui(.footnote))
                            .foregroundStyle(Palette.inkMuted)
                    }
                }
                .padding(.leading, 40)
            }
            Hairline()
        }
    }

    private var history: some View {
        let ranks = store.data.classResults.compactMap { result -> Int? in
            guard let bulletin = store.data.bulletins.first(where: { $0.week == result.week }) else { return nil }
            return ClassmateRules.rank(of: bulletin, in: result)
        }
        return VStack(alignment: .leading, spacing: 4) {
            Text("Your place, week by week")
                .font(Typeface.serif(.body, weight: .semibold))
                .foregroundStyle(Palette.ink)
            Text(ranks.map(String.init).joined(separator: "  ·  ") + "   (oldest to newest, out of 10)")
                .font(Typeface.ui(.footnote))
                .foregroundStyle(Palette.inkMuted)
        }
        .padding(.top, 4)
    }
}
