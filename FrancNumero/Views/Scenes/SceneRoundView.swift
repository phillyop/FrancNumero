import SwiftUI

/// One round of a scene: five things to hear and write down, then a mark out of 20.
struct SceneRoundView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var scenes: SceneStore
    @Environment(\.dismiss) private var dismiss

    let request: SceneRoundRequest
    /// Set when the round is part of an exam: it hands over its mark and missed numbers instead of
    /// paying points or opening speeds.
    var onExamRound: ((Int, [Int]) -> Void)? = nil

    @State private var round: SceneRound?
    @State private var pad = PadState(lengths: [])
    @State private var answer: SceneGrade?
    @State private var reward: SceneReward?
    @State private var openedTier = false
    @State private var confirmLeave = false
    @State private var started = false
    @State private var questWasDone = false
    @State private var questFinishedNow = false

    var body: some View {
        ZStack {
            PaperBackground()
            if let reward, let round {
                resultView(reward, round)
            } else if let round, let item = round.current {
                playView(round, item)
            } else {
                emptyView
            }
        }
        .onAppear {
            guard !started else { return }
            started = true
            start()
        }
        .onDisappear { SpeechService.shared.stop() }
        .confirmationDialog("Leave this round?", isPresented: $confirmLeave, titleVisibility: .visible) {
            Button("Leave round", role: .destructive) { dismiss() }
            Button("Keep going", role: .cancel) {}
        } message: {
            Text("The mark for this round won’t count.")
        }
    }

    // MARK: Setup

    private func start() {
        let records = store.data.records
        let limit = store.unlockedNumbers.last ?? 19
        let context = SceneFactory.Context(limit: limit, weight: { Self.weight(records, $0) }, tier: request.tier)
        let items = SceneFactory.items(kind: request.kind, context: context)
        let fresh = SceneRound(kind: request.kind, tier: request.tier, items: items,
                               readAlong: request.tier == 1 && scenes.data.readAlong,
                               transcript: store.data.showWords)
        round = fresh
        pad = PadState(layout: fresh.current?.layout ?? .slots([]))
        answer = nil
        reward = nil
        openedTier = false
        questWasDone = store.todayQuest?.isDone ?? false
        questFinishedNow = false
        play()
    }

    /// Numbers the learner is weakest on come up more often.
    private static func weight(_ records: [MasteryRecord], _ n: Int) -> Double {
        guard records.indices.contains(n) else { return 1 }
        switch records[n].level {
        case .unseen: return 1.2
        case .shaky: return 3
        case .learning: return 2
        case .solid: return 1
        case .mastered: return 0.6
        }
    }

    // MARK: Actions

    private func play() {
        guard let round, let item = round.current, SpeechService.shared.isAvailable else { return }
        switch round.playback {
        case .sentence(let rate):
            SpeechService.shared.speakSentence(item.spoken, rate: rate)
        case .parts(let rate, let pause):
            if item.parts.isEmpty {
                SpeechService.shared.speakSentence(item.spoken, rate: rate)
            } else {
                SpeechService.shared.speakParts(item.parts, rate: rate, pause: pause)
            }
        }
    }

    private func pardon() {
        guard var current = round, current.askPardon() else { return }
        round = current
        play()
    }

    private func peek() {
        guard var current = round else { return }
        current.peek()
        round = current
    }

    private func check() {
        guard var current = round, let item = current.current, let result = current.submit(pad) else { return }
        round = current
        answer = result

        // What you caught (or missed) in the real world feeds your number mastery.
        for (slot, number) in item.numbers.enumerated() {
            guard let number, result.slotOK.indices.contains(slot) else { continue }
            let outcome: Outcome = result.slotOK[slot] ? (result.helped ? .second : .first) : .failed
            store.record(ExerciseResult(number: number, kind: .dictation, outcome: outcome))
        }
        store.playEffect(result.isCorrect ? .stamp : .strike)
    }

    private func next() {
        guard var current = round else { return }
        current.next()
        round = current
        answer = nil
        if current.isFinished {
            finish(current)
        } else {
            pad = PadState(layout: current.current?.layout ?? .slots([]))
            play()
        }
    }

    private func finish(_ finished: SceneRound) {
        if let onExamRound {
            onExamRound(finished.grade, finished.missedNumbers)
            return
        }
        reward = store.completeSceneRound(grade: finished.grade, pardons: finished.totalPardons,
                                          peeked: finished.anyPeek)
        openedTier = scenes.record(kind: finished.kind, tier: finished.tier,
                                   grade: finished.grade, day: store.todayKey)
        questFinishedNow = !questWasDone && (store.todayQuest?.isDone ?? false)
    }

    // MARK: Playing

    private func playView(_ round: SceneRound, _ item: SceneItem) -> some View {
        VStack(spacing: 0) {
            topBar(round)
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header(item)
                    listenRow(round)
                    if showsWords(round) { wordsBlock(item) }
                    padView(item)
                    if answer == nil {
                        SceneKeypad(
                            showsComma: item.kind == .price,
                            commaEnabled: pad.acceptsComma,
                            onDigit: { pad.digit($0) },
                            onBackspace: { pad.backspace() },
                            onComma: { pad.comma() }
                        )
                    } else {
                        feedback(round, item)
                    }
                }
                .padding(.leading, Metrics.pagePadding)
                .padding(.trailing, 24)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
        }
        .safeAreaInset(edge: .bottom) { bottomBar(round) }
    }

    private func topBar(_ round: SceneRound) -> some View {
        HStack(spacing: 14) {
            Button {
                confirmLeave = true
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Palette.ink)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Leave round")

            HStack(spacing: 8) {
                ForEach(0..<round.items.count, id: \.self) { i in
                    Circle()
                        .fill(dotColor(round, i))
                        .frame(width: 12, height: 12)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Item \(min(round.index + 1, round.items.count)) of \(round.items.count)")

            Spacer()

            Text(SceneTier.name(round.tier))
                .font(Typeface.hand(22, relativeTo: .title3))
                .foregroundStyle(Palette.pen)
        }
        .padding(.leading, 22)
        .padding(.trailing, 22)
        .padding(.top, 4)
    }

    private func dotColor(_ round: SceneRound, _ i: Int) -> Color {
        guard i < round.results.count else {
            return i == round.index ? Palette.ink.opacity(0.5) : Palette.ink.opacity(0.15)
        }
        return round.results[i].isCorrect ? Palette.leaf : Palette.pen
    }

    private func header(_ item: SceneItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(item.kind.title)
                .font(Typeface.hand(30, relativeTo: .title2))
                .foregroundStyle(Palette.pen)
            Text(item.context)
                .font(Typeface.serif(.title3))
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func listenRow(_ round: SceneRound) -> some View {
        let canSpeak = SpeechService.shared.isAvailable
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Button {
                    play()
                } label: {
                    Label("Écouter", systemImage: "speaker.wave.2.fill")
                }
                .buttonStyle(InkButtonStyle(kind: .primary))

                Button {
                    pardon()
                } label: {
                    Text(round.pardonsLeft > 0 ? "Pardon ? (\(round.pardonsLeft))" : "Pardon ?")
                }
                .buttonStyle(InkButtonStyle(kind: .secondary))
                .disabled(round.pardonsLeft == 0 || answer != nil)
                .accessibilityHint("Plays it again, slower. Costs a mark.")
            }
            .disabled(!canSpeak)

            Text(canSpeak
                 ? "Pardon ? says it again slowly, a piece at a time. Each one costs a mark."
                 : "No French voice is installed, so the words are shown instead. See Settings.")
                .font(Typeface.ui(.footnote))
                .foregroundStyle(Palette.inkMuted)
        }
    }

    private func showsWords(_ round: SceneRound) -> Bool {
        round.readAlong || round.transcript || round.peeked || answer != nil || !SpeechService.shared.isAvailable
    }

    private func wordsBlock(_ item: SceneItem) -> some View {
        Text("“\(item.spoken)”")
            .font(Typeface.serif(.title3).italic())
            .foregroundStyle(Palette.inkMuted)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private func padView(_ item: SceneItem) -> some View {
        switch item.layout {
        case .slots:
            if item.kind == .time {
                TimePadView(item: item, pad: pad, answer: answer)
            } else {
                PairPadView(item: item, pad: pad, answer: answer)
            }
        case .price:
            PricePadView(item: item, pad: pad, answer: answer)
        case .date:
            DatePadView(item: item, pad: pad, answer: answer, onMonth: { pad.selectMonth($0) })
        }
    }

    // MARK: Feedback

    @ViewBuilder
    private func feedback(_ round: SceneRound, _ item: SceneItem) -> some View {
        if let result = round.results.last {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(result.isCorrect
                         ? Remark.praise[round.results.count % Remark.praise.count]
                         : Remark.nearMiss[round.results.count % Remark.nearMiss.count])
                        .font(Typeface.hand(30, relativeTo: .title2))
                        .foregroundStyle(result.isCorrect ? Palette.leaf : Palette.pen)
                    Spacer()
                    Text("+\(result.marks) of \(SceneRound.marksPerItem)")
                        .font(Typeface.ui(.headline, weight: .bold))
                        .foregroundStyle(result.isCorrect ? Palette.leaf : Palette.inkMuted)
                }
                Text("How it’s said")
                    .font(Typeface.ui(.footnote, weight: .semibold))
                    .foregroundStyle(Palette.inkMuted)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 8, alignment: .leading)],
                          alignment: .leading, spacing: 8) {
                    ForEach(Array(item.chunks.enumerated()), id: \.offset) { _, chunk in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(chunk.text)
                                .font(Typeface.numeral(22, relativeTo: .title3))
                                .foregroundStyle(Palette.ink)
                            Text(chunk.words)
                                .font(Typeface.serif(.footnote))
                                .foregroundStyle(Palette.inkMuted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Palette.marker.opacity(0.35), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                }
            }
        }
    }

    // MARK: Bottom bar

    private func bottomBar(_ round: SceneRound) -> some View {
        VStack(spacing: 8) {
            if answer == nil {
                if SpeechService.shared.isAvailable && !showsWords(round) {
                    Button {
                        peek()
                    } label: {
                        Text("Show me the words (caps this item at 1 mark)")
                            .font(Typeface.ui(.footnote, weight: .semibold))
                            .foregroundStyle(Palette.inkMuted)
                            .frame(minHeight: 32)
                    }
                }
                Button {
                    check()
                } label: {
                    Text("Vérifier")
                }
                .buttonStyle(InkButtonStyle(kind: .primary))
                .disabled(!pad.isComplete)
            } else {
                Button {
                    next()
                } label: {
                    Text(round.index + 1 >= round.items.count ? "Voir ma note" : "Continuer")
                }
                .buttonStyle(InkButtonStyle(kind: (answer?.isCorrect ?? false) ? .primary : .pen))
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .background(Palette.paper.opacity(0.96))
    }

    // MARK: Result

    private func resultView(_ reward: SceneReward, _ round: SceneRound) -> some View {
        let remark = Remark.forGrade(reward.grade)
        return VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    HStack {
                        Spacer()
                        GradeMark(grade: reward.grade)
                        Spacer()
                    }
                    .padding(.top, 20)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(remark.french)
                            .font(Typeface.hand(44, relativeTo: .largeTitle))
                            .foregroundStyle(Palette.pen)
                        Text(remark.english)
                            .font(Typeface.serif(.body).italic())
                            .foregroundStyle(Palette.inkMuted)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("+\(reward.points) bons points")
                            .font(Typeface.numeral(26, relativeTo: .title2))
                            .foregroundStyle(Palette.ink)
                        if !reward.isDaily {
                            Text("Bonus round: half points.")
                                .font(Typeface.ui(.footnote))
                                .foregroundStyle(Palette.inkMuted)
                        }
                        Text(reward.streak == 1 ? "Day 1 of your run" : "Day \(reward.streak) in a row")
                            .font(Typeface.serif(.body, weight: .medium))
                            .foregroundStyle(Palette.ink)
                        if questFinishedNow {
                            Text("Devoir du jour accompli: +\(QuestRules.rewardPoints) bons points.")
                                .font(Typeface.hand(24, relativeTo: .title3))
                                .foregroundStyle(Palette.pen)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    levelNote(round)
                }
                .padding(.leading, Metrics.pagePadding)
                .padding(.trailing, 24)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)

            VStack(spacing: 8) {
                Button {
                    restart()
                } label: {
                    Text("Encore une")
                }
                .buttonStyle(InkButtonStyle(kind: .primary))
                Button {
                    dismiss()
                } label: {
                    Text("Fermer")
                }
                .buttonStyle(InkButtonStyle(kind: .secondary))
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
        }
        .onAppear {
            store.playEffect(.stamp)
            store.playHaptic(reward.grade >= Remark.excellentFrom ? .excellent : .stamp)
        }
    }

    private func restart() {
        round = nil
        start()
    }

    @ViewBuilder
    private func levelNote(_ round: SceneRound) -> some View {
        if openedTier {
            Text("Niveau \(SceneTier.name(min(round.tier + 1, SceneTier.count))) ouvert !")
                .font(Typeface.hand(30, relativeTo: .title2))
                .foregroundStyle(Palette.pen)
        } else if round.passed {
            Text("Level passed.")
                .font(Typeface.serif(.callout).italic())
                .foregroundStyle(Palette.inkMuted)
        } else {
            Text("Reach \(SceneTier.passMark) out of 20 to open the next speed. Try again at your own pace.")
                .font(Typeface.serif(.callout).italic())
                .foregroundStyle(Palette.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var emptyView: some View {
        VStack(alignment: .leading, spacing: 16) {
            Spacer()
            Text("Nothing to practise yet")
                .font(Typeface.hand(34, relativeTo: .title))
                .foregroundStyle(Palette.pen)
            Text("Something went wrong building this round. Close it and try again.")
                .font(Typeface.serif(.body))
                .foregroundStyle(Palette.inkMuted)
            Spacer()
            Button {
                dismiss()
            } label: {
                Text("Fermer")
            }
            .buttonStyle(InkButtonStyle(kind: .primary))
        }
        .padding(.leading, Metrics.pagePadding)
        .padding(.trailing, 24)
        .padding(.bottom, 16)
    }
}
