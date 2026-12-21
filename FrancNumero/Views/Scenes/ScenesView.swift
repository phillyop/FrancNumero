import SwiftUI

/// The Scènes tab: real-life situations, each practised by ear.
struct ScenesView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var scenes: SceneStore

    private var limit: Int { store.unlockedNumbers.last ?? 10 }

    var body: some View {
        ZStack {
            PaperBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    ForEach(SceneKind.allCases) { kind in
                        SceneCardView(
                            kind: kind,
                            progress: scenes.progress(for: kind),
                            maxTier: scenes.unlockedTier(for: kind),
                            locked: limit < kind.minimumUnlocked,
                            readAlong: Binding(
                                get: { scenes.data.readAlong },
                                set: { scenes.setReadAlong($0) }
                            ),
                            onStart: { tier in
                                scenes.roundRequest = SceneRoundRequest(kind: kind, tier: tier)
                            }
                        )
                    }
                    comingSoon
                }
                .padding(.leading, Metrics.pagePadding)
                .padding(.trailing, 24)
                .padding(.top, 16)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
        }
        .fullScreenCover(item: $scenes.roundRequest) { request in
            SceneRoundView(request: request)
                .environmentObject(store)
                .environmentObject(scenes)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Dans la vraie vie")
                .font(Typeface.hand(38, relativeTo: .largeTitle))
                .foregroundStyle(Palette.pen)
            Text("French people say numbers inside sentences, at speed. Practise the real thing.")
                .font(Typeface.serif(.body))
                .foregroundStyle(Palette.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var comingSoon: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Bientôt")
                .font(Typeface.hand(24, relativeTo: .title3))
                .foregroundStyle(Palette.pen)
            Text("Famous years and your own numbers.")
                .font(Typeface.serif(.callout).italic())
                .foregroundStyle(Palette.inkMuted)
        }
        .padding(.top, 4)
    }
}

// MARK: - One scene card

struct SceneCardView: View {
    let kind: SceneKind
    let progress: SceneProgress
    let maxTier: Int
    let locked: Bool
    @Binding var readAlong: Bool
    var onStart: (Int) -> Void

    @State private var tier = 1

    private var best: Int {
        progress.best.indices.contains(tier - 1) ? progress.best[tier - 1] : 0
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return VStack(alignment: .leading, spacing: 14) {
            Text(kind.title)
                .font(Typeface.hand(34, relativeTo: .title))
                .foregroundStyle(Palette.pen)
                .minimumScaleFactor(0.7)
                .lineLimit(1)

            Text(kind.gloss)
                .font(Typeface.serif(.title3).italic())
                .foregroundStyle(Palette.inkMuted)

            Text(kind.specimen)
                .font(Typeface.numeral(40, relativeTo: .largeTitle))
                .foregroundStyle(Palette.ink)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .background(Palette.surface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Palette.ink.opacity(0.25), lineWidth: 1.2)
                )
                .rotationEffect(.degrees(-1.5))
                .padding(.vertical, 4)
                .accessibilityHidden(true)

            Text(kind.promise)
                .font(Typeface.serif(.body))
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)

            if locked {
                Text(kind.lockReason)
                    .font(Typeface.serif(.callout).italic())
                    .foregroundStyle(Palette.inkMuted)
            } else {
                HStack(spacing: 6) {
                    ForEach(1...SceneTier.count, id: \.self) { chip($0) }
                    Spacer(minLength: 0)
                }
                if best > 0 {
                    Text("Best \(best)/20 at \(SceneTier.name(tier))")
                        .font(Typeface.ui(.footnote))
                        .foregroundStyle(Palette.inkMuted)
                }
                if tier == 1 {
                    VStack(alignment: .leading, spacing: 4) {
                        Toggle(isOn: $readAlong) {
                            Text("Read along at Lent")
                                .font(Typeface.ui(.subheadline, weight: .semibold))
                                .foregroundStyle(Palette.ink)
                        }
                        .tint(Palette.ink)
                        Text(readAlong
                             ? "The French stays on screen while you listen. Switch it off to test your ear."
                             : "The French is hidden. You can still ask to see it, for one mark.")
                            .font(Typeface.ui(.footnote))
                            .foregroundStyle(Palette.inkMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Button {
                    onStart(tier)
                } label: {
                    Text(kind.verb)
                }
                .buttonStyle(InkButtonStyle(kind: .primary))
            }
        }
        .padding(20)
        .background(Palette.surface.opacity(0.35), in: shape)
        .overlay(shape.strokeBorder(Palette.ink.opacity(0.18), lineWidth: 1))
        .opacity(locked ? 0.65 : 1)
        .onAppear { tier = max(1, min(maxTier, SceneTier.count)) }
        .onChange(of: maxTier) { _, newValue in tier = max(1, min(newValue, SceneTier.count)) }
    }

    private func chip(_ t: Int) -> some View {
        let unlocked = t <= maxTier
        let passed = progress.best.indices.contains(t - 1) && progress.best[t - 1] >= SceneTier.passMark
        let selected = tier == t
        return Button {
            tier = t
        } label: {
            HStack(spacing: 4) {
                if passed { Image(systemName: "checkmark") }
                if !unlocked { Image(systemName: "lock.fill") }
                Text(SceneTier.name(t))
                    .lineLimit(1)
            }
            .fixedSize(horizontal: true, vertical: false)
            .font(Typeface.ui(.footnote, weight: .semibold))
            .foregroundStyle(selected ? Palette.onInk : Palette.ink)
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(selected ? Palette.ink : Color.clear, in: Capsule())
            .overlay(Capsule().strokeBorder(Palette.ink.opacity(0.35), lineWidth: 1.2))
            .opacity(unlocked ? 1 : 0.4)
        }
        .buttonStyle(.plain)
        .disabled(!unlocked)
        .accessibilityLabel("\(SceneTier.name(t))\(passed ? ", passed" : "")\(unlocked ? "" : ", locked")")
    }
}
