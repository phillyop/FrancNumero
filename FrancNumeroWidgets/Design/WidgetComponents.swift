import SwiftUI
import WidgetKit

// MARK: - The run, as a bookmark ribbon

struct RunRibbon: View {
    let count: Int
    let active: Bool
    var height: CGFloat = 54

    var body: some View {
        ZStack(alignment: .top) {
            Image(systemName: "bookmark.fill")
                .font(.system(size: height))
                .foregroundStyle(active ? WPalette.pen : WPalette.ink.opacity(0.16))
                .widgetAccentable(active)
            VStack(spacing: -2) {
                Text("\(count)")
                    .font(WFont.numeral(height * 0.36))
                Text(count == 1 ? "day" : "days")
                    .font(WFont.ui(height * 0.13, weight: .semibold))
            }
            .foregroundStyle(active ? Color.white : WPalette.inkMuted)
            .padding(.top, height * 0.12)
        }
        .frame(width: height * 0.78)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(count) day run")
    }
}

// MARK: - Handmade paper pieces

/// Colours that stay the same in light and dark mode, because they are physical things: a yellow
/// highlighter-paper flap, a blue pen, a sheet of gommettes. (The palette's yellow turns pale in dark
/// mode, which would wash out red writing on it.)
enum WSticker {
    static let ink = Color(red: 0.106, green: 0.165, blue: 0.537)
    static let red = Color(red: 0.824, green: 0.157, blue: 0.231)
    static let green = Color(red: 0.086, green: 0.471, blue: 0.294)
    static let blue = Color(red: 0.184, green: 0.333, blue: 0.784)
    static let orange = Color(red: 0.910, green: 0.502, blue: 0.102)
    static let flap = Color(red: 1.0, green: 0.878, blue: 0.353)
    static let blankFlap = Color(red: 0.88, green: 0.89, blue: 0.93)
    static let blankInk = Color(red: 0.361, green: 0.384, blue: 0.584)
}

/// One of the two halves of a square, split along the diagonal from top-left to bottom-right.
struct CornerTriangle: Shape {
    enum Half {
        /// The upper right: the corner that was folded away.
        case cutAway
        /// The lower left: the flap that was folded over.
        case flap
    }

    let half: Half

    func path(in rect: CGRect) -> Path {
        var path = Path()
        switch half {
        case .cutAway:
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        case .flap:
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        }
        path.closeSubpath()
        return path
    }
}

/// The run, written on a folded page corner like a dog-ear: the number of days is on the flap.
/// `size` is the width and height of the square the corner sits in.
struct DogEarCount: View {
    let count: Int
    let active: Bool
    let label: String
    var size: CGFloat = 132

    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        if renderingMode == .fullColor {
            fullColorBody
        } else {
            tintedBody
        }
    }

    /// On a tinted or clear Home Screen the system recolours everything to one colour, so a filled flap
    /// would swallow its own number. There the corner is just an outline, with the number inside it.
    private var tintedBody: some View {
        ZStack(alignment: .topLeading) {
            CornerTriangle(half: .flap)
                .fill(Color.white.opacity(0.14))
            CornerTriangle(half: .flap)
                .stroke(Color.white, lineWidth: 1.6)
                .widgetAccentable(active)

            Text("\(count)")
                .font(WFont.numeral(size * 0.34))
                .foregroundStyle(Color.white)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(width: size * 0.46)
                .rotationEffect(.degrees(-7))
                .position(x: size * 0.30, y: size * 0.70)

            Text(label)
                .font(WFont.hand(size * 0.115))
                .foregroundStyle(Color.white.opacity(0.9))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: size * 0.6)
                .rotationEffect(.degrees(-3))
                .position(x: size * 0.34, y: size * 0.92)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(count == 1 ? "1 day run" : "\(count) day run")
    }

    private var fullColorBody: some View {
        ZStack(alignment: .topLeading) {
            // What shows where the corner was folded away.
            CornerTriangle(half: .cutAway)
                .fill(WPalette.ink.opacity(0.16))

            // The flap, lit along the fold, with a soft shadow on the page.
            CornerTriangle(half: .flap)
                .fill(active ? WSticker.flap : WSticker.blankFlap)
                .overlay(
                    CornerTriangle(half: .flap)
                        .fill(LinearGradient(colors: [Color.white.opacity(0.5), Color.white.opacity(0)],
                                             startPoint: .topTrailing, endPoint: .bottomLeading))
                )
                .shadow(color: Color.black.opacity(0.28), radius: 3, x: -1.5, y: 2)
                .widgetAccentable(active)

            // The crease.
            Path { path in
                path.move(to: .zero)
                path.addLine(to: CGPoint(x: size, y: size))
            }
            .stroke(Color.black.opacity(0.22), lineWidth: 1)

            Text("\(count)")
                .font(WFont.numeral(size * 0.34))
                .foregroundStyle(active ? WSticker.red : WSticker.blankInk)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(width: size * 0.46)
                .rotationEffect(.degrees(-7))
                .widgetAccentable(active)
                .position(x: size * 0.30, y: size * 0.70)

            Text(label)
                .font(WFont.hand(size * 0.115))
                .foregroundStyle(active ? WSticker.ink : WSticker.blankInk)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: size * 0.6)
                .rotationEffect(.degrees(-3))
                .position(x: size * 0.34, y: size * 0.92)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(count == 1 ? "1 day run" : "\(count) day run")
    }
}

/// A strip of washi tape with zigzag ends.
struct TapeShape: Shape {
    var tooth: CGFloat = 3

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let steps = max(2, Int(rect.height / tooth))
        let h = rect.height / CGFloat(steps)
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        for i in 0..<steps {
            let y = rect.minY + h * CGFloat(i)
            path.addLine(to: CGPoint(x: rect.maxX - tooth, y: y + h / 2))
            path.addLine(to: CGPoint(x: rect.maxX, y: y + h))
        }
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        for i in 0..<steps {
            let y = rect.maxY - h * CGFloat(i)
            path.addLine(to: CGPoint(x: rect.minX + tooth, y: y - h / 2))
            path.addLine(to: CGPoint(x: rect.minX, y: y - h))
        }
        path.closeSubpath()
        return path
    }
}

/// Slanted lines, for the stripes on the tape.
struct Stripes: Shape {
    var spacing: CGFloat = 7

    func path(in rect: CGRect) -> Path {
        var path = Path()
        var x = rect.minX - rect.height
        while x < rect.maxX {
            path.move(to: CGPoint(x: x, y: rect.maxY))
            path.addLine(to: CGPoint(x: x + rect.height, y: rect.minY))
            x += spacing
        }
        return path
    }
}

/// A line of text on a strip of striped washi tape, like a label stuck on a school book.
struct WashiTape: View {
    let text: String
    var width: CGFloat = 118
    var height: CGFloat = 22
    var fontSize: CGFloat = 11

    @Environment(\.widgetRenderingMode) private var renderingMode

    private var tinted: Bool { renderingMode != .fullColor }

    var body: some View {
        Text(text)
            .font(WFont.serif(fontSize, weight: .medium).italic())
            .foregroundStyle(tinted ? Color.white : WSticker.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(width: width, height: height)
            .background(tape)
    }

    @ViewBuilder
    private var tape: some View {
        if tinted {
            // Pale tape under pale text would vanish, so on a tinted Home Screen it is a faint dark strip.
            TapeShape().fill(Color.black.opacity(0.3))
        } else {
            ZStack {
                TapeShape().fill(WPalette.sky.opacity(0.9))
                Stripes()
                    .stroke(Color.white.opacity(0.35), lineWidth: 2)
                    .clipShape(TapeShape())
            }
            .shadow(color: Color.black.opacity(0.18), radius: 1.5, x: 0, y: 1)
        }
    }
}

/// A hand-drawn wavy underline.
struct Squiggle: Shape {
    var waves = 7

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let step = rect.width / CGFloat(waves * 2)
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        for i in 0..<(waves * 2) {
            let x = rect.minX + step * CGFloat(i)
            let up = i % 2 == 0
            path.addQuadCurve(to: CGPoint(x: x + step, y: rect.midY),
                              control: CGPoint(x: x + step / 2, y: up ? rect.minY : rect.maxY))
        }
        return path
    }
}

/// A four-pointed doodle star.
struct Sparkle: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        let k = r * 0.28
        var path = Path()
        path.move(to: CGPoint(x: c.x, y: c.y - r))
        path.addQuadCurve(to: CGPoint(x: c.x + r, y: c.y), control: CGPoint(x: c.x + k, y: c.y - k))
        path.addQuadCurve(to: CGPoint(x: c.x, y: c.y + r), control: CGPoint(x: c.x + k, y: c.y + k))
        path.addQuadCurve(to: CGPoint(x: c.x - r, y: c.y), control: CGPoint(x: c.x - k, y: c.y + k))
        path.addQuadCurve(to: CGPoint(x: c.x, y: c.y - r), control: CGPoint(x: c.x - k, y: c.y - k))
        path.closeSubpath()
        return path
    }
}

// MARK: - The week, as a sheet of gommettes

/// The last seven days: each day you wrote is a coloured sticker, today is a dashed circle waiting for one.
struct WeekStickers: View {
    let days: [WidgetSnapshot.WeekDay]
    var size: CGFloat = 19
    var showsLetters = true

    private static let colours: [Color] = [WSticker.red, WSticker.green, WSticker.blue, WSticker.orange]

    var body: some View {
        HStack(spacing: size * 0.26) {
            ForEach(Array(days.enumerated()), id: \.element.id) { index, day in
                VStack(spacing: 2) {
                    sticker(day, index)
                        .frame(width: size, height: size)
                    if showsLetters {
                        Text(day.letter)
                            .font(WFont.ui(size * 0.4, weight: day.isToday ? .bold : .regular))
                            .foregroundStyle(day.isToday ? WPalette.ink : WPalette.inkMuted)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(days.filter { $0.done }.count) of the last 7 days written")
    }

    @ViewBuilder
    private func sticker(_ day: WidgetSnapshot.WeekDay, _ index: Int) -> some View {
        if day.done {
            Circle()
                .fill(Self.colours[index % Self.colours.count])
                .overlay(
                    Image(systemName: "checkmark")
                        .font(.system(size: size * 0.46, weight: .heavy))
                        .foregroundStyle(Color.white)
                )
                .overlay(Circle().strokeBorder(Color.white.opacity(0.55), lineWidth: 1))
                .shadow(color: Color.black.opacity(0.25), radius: 1, x: 0.5, y: 1)
                .rotationEffect(.degrees(index.isMultiple(of: 2) ? -6 : 5))
                .widgetAccentable()
        } else if day.excused {
            Circle()
                .strokeBorder(WPalette.inkMuted, lineWidth: 1.2)
                .overlay(
                    Image(systemName: "envelope.fill")
                        .font(.system(size: size * 0.36))
                        .foregroundStyle(WPalette.inkMuted)
                )
        } else {
            Circle()
                .strokeBorder(
                    WPalette.ink.opacity(day.isToday ? 0.75 : 0.28),
                    style: StrokeStyle(lineWidth: day.isToday ? 1.8 : 1.2, dash: [2.5, 2.5])
                )
        }
    }
}

// MARK: - Small progress bar

struct WidgetBar: View {
    let value: Double
    var tint: Color = WPalette.ink
    var height: CGFloat = 5

    var body: some View {
        let clamped = min(1, max(0, value))
        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(WPalette.ink.opacity(0.12))
                if clamped > 0 {
                    Capsule()
                        .fill(tint)
                        .frame(width: max(height, geo.size.width * CGFloat(clamped)))
                }
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

// MARK: - Lock Screen: week ring and dots

/// Seven arcs around a circle, one per day, ending at the top with today.
/// Lock Screen widgets are drawn in a single tint, so this only uses opacity to tell days apart.
struct WeekRing: View {
    let days: [WidgetSnapshot.WeekDay]
    var lineWidth: CGFloat = 4.5

    var body: some View {
        ZStack {
            ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                Circle()
                    .trim(from: start(index), to: end(index))
                    .stroke(
                        Color.primary,
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                    )
                    .opacity(day.done || day.excused ? 1 : 0.25)
                    .rotationEffect(.degrees(-90))
            }
        }
    }

    private func start(_ index: Int) -> CGFloat { CGFloat(index) / 7 + 0.014 }
    private func end(_ index: Int) -> CGFloat { CGFloat(index + 1) / 7 - 0.014 }
}

struct AccessoryDots: View {
    let days: [WidgetSnapshot.WeekDay]
    var size: CGFloat = 8

    var body: some View {
        HStack(spacing: 4) {
            ForEach(days) { day in
                if day.done || day.excused {
                    Circle().fill(Color.primary).frame(width: size, height: size)
                } else {
                    Circle()
                        .strokeBorder(Color.primary.opacity(day.isToday ? 1 : 0.4), lineWidth: 1.2)
                        .frame(width: size, height: size)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - The hundred chart

/// Every number from 0 to 100, coloured by how well it is known. Locked chapters are dimmed.
struct MasteryGrid: View {
    let snapshot: WidgetSnapshot
    let tile: CGFloat
    let gap: CGFloat
    var showNumbers = false
    var includeCent = false

    var body: some View {
        VStack(alignment: .leading, spacing: gap) {
            ForEach(0..<10, id: \.self) { row in
                HStack(spacing: gap) {
                    ForEach(0..<10, id: \.self) { col in
                        cell(row * 10 + col)
                    }
                }
            }
            if includeCent {
                HStack(spacing: gap) {
                    cell(100)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(snapshot.solidCount) of 101 numbers solid")
    }

    private func cell(_ n: Int) -> some View {
        let level = snapshot.masteryLevel(of: n)
        let shape = RoundedRectangle(cornerRadius: max(2, tile * 0.2), style: .continuous)
        return shape
            .fill(WMastery.fill(level))
            .overlay(shape.strokeBorder(WPalette.ink.opacity(level == 0 ? 0.22 : 0), lineWidth: 0.6))
            .frame(width: tile, height: tile)
            .overlay {
                if showNumbers {
                    Text("\(n)")
                        .font(WFont.numeral(tile * (n == 100 ? 0.34 : 0.44)))
                        .foregroundStyle(WMastery.text(level))
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                }
            }
            .opacity(snapshot.isUnlocked(n) ? 1 : 0.35)
            .widgetAccentable(level >= 3)
    }
}
