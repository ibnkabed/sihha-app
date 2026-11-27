import SwiftUI

let brandGreen = Color(red: 0x14 / 255, green: 0x93 / 255, blue: 0x6C / 255)
let brandAmber = Color(red: 0xD9 / 255, green: 0x82 / 255, blue: 0x2B / 255)
let brandRed = Color(red: 0xD6 / 255, green: 0x45 / 255, blue: 0x45 / 255)

func levelColor(_ l: Level) -> Color {
    switch l {
    case .low: return brandAmber
    case .high: return brandRed
    case .normal: return brandGreen
    case .unknown: return .secondary
    }
}

func levelText(_ l: Level) -> String {
    switch l {
    case .low: return tr("Low", "منخفض")
    case .high: return tr("High", "مرتفع")
    case .normal: return tr("In range", "طبيعي")
    case .unknown: return tr("No range", "بلا مدى")
    }
}

struct LevelChip: View {
    let level: Level
    var body: some View {
        Text(levelText(level))
            .font(.caption.weight(.semibold))
            .foregroundStyle(levelColor(level))
            .padding(.horizontal, 10)
            .padding(.vertical, 3)
            .background(levelColor(level).opacity(0.12), in: Capsule())
    }
}

/// A thin line of a test's values, for the cards.
struct Sparkline: View {
    let values: [Double]
    var body: some View {
        GeometryReader { g in
            let lo = values.min() ?? 0
            let span = max((values.max() ?? 0) - lo, 0.000001)
            Path { p in
                for (i, v) in values.enumerated() {
                    let x = g.size.width * CGFloat(i) / CGFloat(max(values.count - 1, 1))
                    let y = g.size.height - g.size.height * CGFloat((v - lo) / span)
                    if i == 0 { p.move(to: CGPoint(x: x, y: y)) } else { p.addLine(to: CGPoint(x: x, y: y)) }
                }
            }
            .stroke(brandGreen, lineWidth: 2)
        }
    }
}

/// A test's history with its reference band, drawn only when the band is near the values.
struct HistoryChart: View {
    let series: TestSeries

    private struct Plot {
        var points: [CGPoint] = []
        var band: CGRect?
    }

    private func plot(in size: CGSize) -> Plot {
        let v = series.results.map(\.value)
        let r = series.latest
        let vMin = v.min() ?? 0
        let vMax = v.max() ?? 0
        let vSpan: Double = vMax - vMin > 0 ? vMax - vMin : max(vMax * 0.2, 1)
        let near = [r.low, r.high].compactMap { $0 }.filter { $0 >= vMin - 2 * vSpan && $0 <= vMax + 2 * vSpan }
        let all = v + near
        let aMin = all.min() ?? 0
        let aMax = all.max() ?? 0
        let pad: Double = (aMax - aMin > 0 ? aMax - aMin : vSpan) * 0.15
        let lo = aMin - pad
        let hi = aMax + pad
        let span: Double = hi - lo > 0 ? hi - lo : 1
        let h = size.height
        let w = size.width
        func y(_ x: Double) -> CGFloat { h - h * CGFloat((x - lo) / span) }
        var out = Plot()
        for (i, x) in v.enumerated() {
            let px: CGFloat = v.count == 1 ? w / 2 : w * CGFloat(i) / CGFloat(v.count - 1)
            out.points.append(CGPoint(x: px, y: y(x)))
        }
        if r.low != nil || r.high != nil {
            let top = max(y(min(r.high ?? hi, hi)), 0)
            let bottom = min(y(max(r.low ?? lo, lo)), h)
            if bottom > top { out.band = CGRect(x: 0, y: top, width: w, height: bottom - top) }
        }
        return out
    }

    var body: some View {
        GeometryReader { g in
            let p = plot(in: g.size)
            ZStack(alignment: .topLeading) {
                if let band = p.band {
                    Rectangle().fill(brandGreen.opacity(0.10))
                        .frame(width: band.width, height: band.height)
                        .offset(x: band.minX, y: band.minY)
                }
                Path { path in
                    path.move(to: CGPoint(x: 0, y: g.size.height))
                    path.addLine(to: CGPoint(x: g.size.width, y: g.size.height))
                }
                .stroke(Color.secondary.opacity(0.4), lineWidth: 1)
                Path { path in
                    for (i, pt) in p.points.enumerated() {
                        if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
                    }
                }
                .stroke(brandGreen, lineWidth: 3)
                ForEach(Array(series.results.enumerated()), id: \.offset) { item in
                    Circle()
                        .fill(dotColor(item.element.level))
                        .frame(width: 10, height: 10)
                        .position(p.points[item.offset])
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func dotColor(_ l: Level) -> Color {
        switch l {
        case .low: return brandAmber
        case .high: return brandRed
        default: return brandGreen
        }
    }
}

/// Daily bars for the watch data.
struct Bars: View {
    let values: [DayValue]
    var body: some View {
        GeometryReader { g in
            let top = max(values.map(\.value).max() ?? 1, 0.000001)
            let w = g.size.width / (CGFloat(values.count) * 1.5)
            ZStack(alignment: .bottomLeading) {
                ForEach(Array(values.enumerated()), id: \.offset) { item in
                    RoundedRectangle(cornerRadius: 3)
                        .fill(brandGreen)
                        .frame(width: w, height: max(g.size.height * CGFloat(item.element.value / top), 2))
                        .offset(x: CGFloat(item.offset) * w * 1.5)
                }
            }
            .frame(width: g.size.width, height: g.size.height, alignment: .bottomLeading)
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

struct SeriesCard: View {
    let series: TestSeries
    var body: some View {
        let r = series.latest
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(series.name).font(.headline)
                HStack(alignment: .lastTextBaseline, spacing: 4) {
                    Text(fmt(r.value)).font(.title.bold()).foregroundStyle(levelColor(r.level))
                    Text(r.unit).foregroundStyle(.secondary)
                }
                Text("\(tr("Range", "المدى")) \(rangeText(r)) · \(r.date)").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 6) {
                LevelChip(level: r.level)
                if let c = series.change {
                    Label(" \(signed(c))%", systemImage: c >= 0 ? "arrow.up.right" : "arrow.down.right")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if series.results.count > 1 {
                    Sparkline(values: series.results.map(\.value)).frame(width: 90, height: 28)
                        .environment(\.layoutDirection, .leftToRight)
                }
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }
}
