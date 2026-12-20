import SwiftUI

/// Draws the tide as a picture instead of a list of times:
/// water rises and falls, and the flat you can walk on shows up as sand above the water.
/// The last stretch before the water returns is painted red: that is when you must already be leaving.
struct TidePicture: View {
    struct Marker {
        let date: Date
        let title: String
        let color: Color
    }

    let curve: TideCurve
    let start: Date
    let end: Date
    let windows: [LowTideWindow]
    let now: Date
    /// Labelled moments drawn under the picture (들어감 · 간조 · 철수).
    var markers: [Marker] = []
    /// Label every high and low inside the range with its time.
    var labelsExtremes = false

    static let sand = Color(red: 0.90, green: 0.78, blue: 0.54)
    static let leave = Color(red: 1.0, green: 0.36, blue: 0.30)

    var body: some View {
        Canvas { context, size in
            draw(in: &context, size: size)
        }
        .accessibilityHidden(true)
    }

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        let samples = curve.samples(from: start, to: end, step: 5 * 60)
        guard samples.count > 2,
              let lowest = samples.map(\.level).min(),
              let highest = samples.map(\.level).max(),
              highest - lowest > 1
        else { return }

        let top: CGFloat = 20
        let bottom: CGFloat = markers.isEmpty ? (labelsExtremes ? 18 : 0) : 40
        let plot = CGRect(x: 0, y: top, width: size.width, height: size.height - top - bottom)
        let span = end.timeIntervalSince(start)

        func x(_ date: Date) -> CGFloat { plot.minX + plot.width * date.timeIntervalSince(start) / span }
        // The lowest water still leaves a strip of sea at the bottom, so the picture never looks empty.
        func y(_ level: Double) -> CGFloat { plot.minY + plot.height * 0.82 * (1 - (level - lowest) / (highest - lowest)) }
        func point(_ date: Date) -> CGPoint? { curve.level(at: date).map { CGPoint(x: x(date), y: y($0)) } }

        // Water
        var surface = Path()
        surface.addLines(samples.map { CGPoint(x: x($0.date), y: y($0.level)) })
        var water = surface
        water.addLine(to: CGPoint(x: plot.maxX, y: plot.maxY))
        water.addLine(to: CGPoint(x: plot.minX, y: plot.maxY))
        water.closeSubpath()
        context.fill(water, with: .linearGradient(
            Gradient(colors: [Color(red: 0.30, green: 0.72, blue: 0.90).opacity(0.90), Color(red: 0.08, green: 0.32, blue: 0.56).opacity(0.75)]),
            startPoint: CGPoint(x: 0, y: plot.minY), endPoint: CGPoint(x: 0, y: plot.maxY)))

        // Exposed flat: between the workable level and the water, while the water is below it.
        for window in windows where window.floodThresholdTime > start && window.workableStart < end {
            let flatY = y(window.thresholdLevel)
            func lens(from: Date, to: Date) -> Path? {
                let from = max(from, start), to = min(to, end)
                guard to > from else { return nil }
                let edge = curve.samples(from: from, to: to, step: 5 * 60)
                    .map { CGPoint(x: x($0.date), y: max(y($0.level), flatY)) }
                guard let first = edge.first, let last = edge.last else { return nil }
                var path = Path()
                path.addLines([CGPoint(x: first.x, y: flatY), CGPoint(x: last.x, y: flatY)] + edge.reversed())
                path.closeSubpath()
                return path
            }
            if let flat = lens(from: window.workableStart, to: window.floodThresholdTime) {
                context.fill(flat, with: .color(Self.sand))
            }
            if let margin = lens(from: window.exitDeadline, to: window.floodThresholdTime) {
                context.fill(margin, with: .color(Self.leave))
            }
        }

        context.stroke(surface, with: .color(.white.opacity(0.9)), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

        // High / low times
        if labelsExtremes {
            for extreme in curve.extremes where extreme.date > start && extreme.date < end {
                let isHigh = extreme.kind == .high
                let at = CGPoint(x: min(max(x(extreme.date), 40), size.width - 40), y: y(extreme.level) + (isHigh ? -4 : 6))
                let text = Text("\(isHigh ? "만조" : "간조") \(Formatters.time.string(from: extreme.date))")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white.opacity(isHigh ? 0.75 : 1))
                context.draw(text, at: at, anchor: isHigh ? .bottom : .top)
            }
        }

        // Labelled moments
        for marker in markers where marker.date >= start && marker.date <= end {
            guard let on = point(marker.date) else { continue }
            var stem = Path()
            stem.move(to: on)
            stem.addLine(to: CGPoint(x: on.x, y: plot.maxY + 4))
            context.stroke(stem, with: .color(marker.color.opacity(0.9)), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
            context.fill(Path(ellipseIn: CGRect(x: on.x - 4, y: on.y - 4, width: 8, height: 8)), with: .color(marker.color))

            let labelX = min(max(on.x, 24), size.width - 24)
            context.draw(Text(marker.title).font(.caption2).foregroundStyle(.white.opacity(0.7)),
                         at: CGPoint(x: labelX, y: plot.maxY + 6), anchor: .top)
            context.draw(Text(Formatters.time.string(from: marker.date)).font(.footnote.bold().monospacedDigit()).foregroundStyle(marker.color),
                         at: CGPoint(x: labelX, y: plot.maxY + 20), anchor: .top)
        }

        // Now
        if now > start, now < end, let on = point(now) {
            var line = Path()
            line.move(to: CGPoint(x: on.x, y: plot.minY - 4))
            line.addLine(to: CGPoint(x: on.x, y: plot.maxY))
            context.stroke(line, with: .color(.orange), lineWidth: 1.5)
            context.fill(Path(ellipseIn: CGRect(x: on.x - 7, y: on.y - 7, width: 14, height: 14)), with: .color(.orange.opacity(0.35)))
            context.fill(Path(ellipseIn: CGRect(x: on.x - 4, y: on.y - 4, width: 8, height: 8)), with: .color(.orange))
            context.draw(Text("지금").font(.caption2.bold()).foregroundStyle(.orange),
                         at: CGPoint(x: min(max(on.x, 14), size.width - 14), y: plot.minY - 5), anchor: .bottom)
        }
    }
}

/// What the colours in the picture mean.
struct TidePictureLegend: View {
    var body: some View {
        HStack(spacing: 14) {
            swatch(TidePicture.sand, "걸을 수 있는 갯벌")
            swatch(TidePicture.leave, "나와야 하는 시간")
        }
        .font(.caption)
        .foregroundStyle(.white.opacity(0.85))
    }

    private func swatch(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 14, height: 10)
            Text(text)
        }
    }
}
