import SwiftUI

struct ExamRequest: Identifiable {
    let id = UUID()
    /// For a bac blanc this is only a placeholder; the rounds come from `ClassRules.bacBlancRounds`.
    let exam: ExamID
    var bacBlanc = false
}

/// A scene exam: its rounds one after another, then the mark. (The entrance exam is a page of
/// questions and is run by `LessonFlowView`.)
struct ExamFlowView: View {
    let request: ExamRequest

    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    private enum Stage: Equatable { case intro, round(Int), result }

    @State private var stage: Stage = .intro
    @State private var marks: [Int] = []
    @State private var missed: [Int] = []
    @State private var attempt = 0
    @State private var outcome: ExamOutcome?

    private var rounds: [ExamID.SceneRoundPlan] {
        if request.bacBlanc { return ClassRules.bacBlancRounds }
        if case .rounds(let plan) = request.exam.plan { return plan }
        return []
    }

    private var bestScore: Int {
        request.bacBlanc ? store.data.bacBlanc.best : (store.data.exams[request.exam.rawValue]?.best ?? 0)
    }

    var body: some View {
        ZStack {
            PaperBackground()
            switch stage {
            case .intro:
                intro
            case .round(let index):
                SceneRoundView(request: SceneRoundRequest(kind: rounds[index].kind, tier: rounds[index].tier),
                               onExamRound: { mark, wrong in roundFinished(index, mark, wrong) })
                    .id("\(attempt)-\(index)")
            case .result:
                if let outcome {
                    ExamResultView(exam: request.exam, outcome: outcome, standing: store.classStanding,
                                   best: bestScore, practice: request.bacBlanc,
                                   canRevise: !missed.isEmpty,
                                   onRevise: { revise() }, onRetry: { retry() }, onClose: { dismiss() })
                }
            }
        }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer()
            Text("Examen")
                .font(Typeface.hand(46, relativeTo: .largeTitle))
                .foregroundStyle(Palette.pen)
            Text(request.bacBlanc ? "Bac blanc" : request.exam.title.prefix(1).uppercased() + request.exam.title.dropFirst())
                .font(Typeface.serif(.title2, weight: .semibold))
                .foregroundStyle(Palette.ink)
            Text(blurb)
                .font(Typeface.serif(.body))
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(request.bacBlanc
                 ? "A practice for the top of the class: no class to win, just a score to beat. Only your best is kept, and you can sit it as often as you like."
                 : "Pass mark 10 out of 20. Mentions go up to Très bien. Fail and nothing is lost: you revise and try again, and a passed exam can be sat again to raise your mention.")
                .font(Typeface.ui(.footnote))
                .foregroundStyle(Palette.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            Button {
                marks = []
                missed = []
                stage = .round(0)
            } label: {
                Text("Commencer")
            }
            .buttonStyle(InkButtonStyle(kind: .primary))
            Button {
                dismiss()
            } label: {
                Text("Plus tard")
            }
            .buttonStyle(InkButtonStyle(kind: .secondary))
        }
        .padding(.leading, Metrics.pagePadding)
        .padding(.trailing, 24)
        .padding(.bottom, 16)
    }

    private var blurb: String {
        if request.bacBlanc {
            return "One round of each scene, all at Rapide. The marks are averaged."
        }
        if request.exam == .brevet {
            return "One round of each scene: the phone, the till, the clock and the date. The marks are averaged."
        }
        let name = rounds.first?.kind.title ?? ""
        return "Two rounds of \(name): the first at Normal speed, the second at Rapide. The marks are averaged."
    }

    private func roundFinished(_ index: Int, _ mark: Int, _ wrong: [Int]) {
        marks.append(mark)
        missed += wrong
        if index + 1 < rounds.count {
            stage = .round(index + 1)
        } else {
            let grade = ClassRules.grade(roundMarks: marks)
            outcome = request.bacBlanc ? store.recordBacBlanc(grade: grade) : store.recordExam(request.exam, grade: grade)
            stage = .result
        }
    }

    private func retry() {
        attempt += 1
        marks = []
        missed = []
        stage = .intro
    }

    private func revise() {
        let numbers = ClassRules.revisionNumbers(missed: missed)
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            store.lessonRequest = LessonRequest(forced: numbers)
        }
    }
}

/// How an exam went: the mark, the mention, and what to do next.
struct ExamResultView: View {
    let exam: ExamID
    let outcome: ExamOutcome
    /// Where the learner stands after this sitting.
    let standing: ClassStanding
    /// The best grade so far for this exam, this sitting included.
    let best: Int
    /// A bac blanc: no class at stake, just a score to beat.
    var practice = false
    let canRevise: Bool
    var onRevise: () -> Void
    var onRetry: () -> Void
    var onClose: () -> Void

    private var headline: (french: String, english: String) {
        if practice {
            return outcome.newBest
                ? ("Nouveau record !", "A new best for the bac blanc.")
                : ("Bac blanc terminé.", "Your best is \(best) out of 20. Beat it.")
        }
        if outcome.passed {
            if outcome.firstPass {
                if exam == .brevet { return ("Brevet obtenu !", "You have passed the brevet.") }
                let next = standing.current?.rawValue ?? "the next class"
                return ("Admis !", "You’ve passed. Welcome to \(next).")
            }
            if outcome.improvedMention { return ("Mention améliorée !", "A higher mention than before.") }
            if outcome.newBest { return ("Nouveau record !", "Your best mark for this exam, \(best) out of 20.") }
            return ("Reçu.", "Passed again. Your best stays at \(best) out of 20.")
        }
        return ("Rattrapage.", "Not this time. Revise, then try again. Nothing is lost.")
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    HStack {
                        Spacer()
                        GradeMark(grade: outcome.grade)
                        Spacer()
                    }
                    .padding(.top, 20)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(headline.french)
                            .font(Typeface.hand(44, relativeTo: .largeTitle))
                            .foregroundStyle(outcome.passed ? Palette.leaf : Palette.pen)
                        Text(headline.english)
                            .font(Typeface.serif(.body).italic())
                            .foregroundStyle(Palette.inkMuted)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        if let mention = outcome.mention {
                            Text("Mention \(mention.title)")
                                .font(Typeface.serif(.title3, weight: .semibold))
                                .foregroundStyle(Palette.ink)
                        }
                        if best > outcome.grade, let bestMention = Mention.forGrade(best) {
                            Text("Your best: \(bestMention.title) (\(best) out of 20)")
                                .font(Typeface.ui(.footnote))
                                .foregroundStyle(Palette.inkMuted)
                        }
                    }
                }
                .padding(.leading, Metrics.pagePadding)
                .padding(.trailing, 24)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)

            VStack(spacing: 8) {
                if practice {
                    Button { onRetry() } label: { Text("Encore une") }
                        .buttonStyle(InkButtonStyle(kind: .primary))
                    Button { onClose() } label: { Text("Fermer") }
                        .buttonStyle(InkButtonStyle(kind: .secondary))
                } else if outcome.passed {
                    Button { onClose() } label: { Text("Fermer") }
                        .buttonStyle(InkButtonStyle(kind: .primary))
                    if outcome.grade < 16 {
                        Button { onRetry() } label: { Text("Try for a higher mention") }
                            .buttonStyle(InkButtonStyle(kind: .secondary))
                    }
                } else {
                    if canRevise {
                        Button { onRevise() } label: { Text("Revision page") }
                            .buttonStyle(InkButtonStyle(kind: .primary))
                    }
                    Button { onRetry() } label: { Text("Try again") }
                        .buttonStyle(InkButtonStyle(kind: canRevise ? .secondary : .primary))
                    Button { onClose() } label: { Text("Fermer") }
                        .buttonStyle(InkButtonStyle(kind: .secondary))
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 4)
            .padding(.bottom, 16)
        }
    }
}
