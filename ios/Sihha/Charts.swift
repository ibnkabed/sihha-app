import Charts
import SwiftUI

/// A test's history with its lab range as a green band, drawn only when the range is near the values.
struct HistoryChart: View {
    let series: TestSeries

    private struct Point: Identifiable {
        let id: Int
        let result: LabResult
        let date: Date
    }

    private var points: [Point] {
        series.results.enumerated().map { Point(id: $0.offset, result: $0.element, date: Day.date($0.element.date) ?? Date()) }
    }

    var body: some View {
        let v = series.results.map(\.value), r = series.latest
        let low = v.min() ?? 0, high = v.max() ?? 0
        let span = high - low > 0 ? high - low : max(abs(high) * 0.2, 1)
        let near = [r.low, r.high].compactMap { $0 }.filter { $0 >= low - 2 * span && $0 <= high + 2 * span }
        let bottom = min(low, near.min() ?? low) - span * 0.2, top = max(high, near.max() ?? high) + span * 0.2
        let bandLow = max(r.low ?? bottom, bottom), bandHigh = min(r.high ?? top, top)
        Chart {
            if r.low != nil || r.high != nil, bandHigh > bandLow {
                RectangleMark(yStart: .value("", bandLow), yEnd: .value("", bandHigh)).foregroundStyle(Look.band.opacity(0.35))
            }
            ForEach(points) { p in
                LineMark(x: .value("", p.date), y: .value("", p.result.value)).foregroundStyle(Look.accent).lineStyle(StrokeStyle(lineWidth: 2.5))
            }
            ForEach(points) { p in
                PointMark(x: .value("", p.date), y: .value("", p.result.value)).symbolSize(80)
                    .foregroundStyle(p.result.level == .low || p.result.level == .high ? Look.ringFar : Look.ringGood)
            }
        }
        .chartYScale(domain: bottom...top)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 3)) { value in
                AxisGridLine().foregroundStyle(Look.line)
                AxisValueLabel { if let d = value.as(Date.self) { Text(Day.shown(Day.string(d), year: false)).font(.caption2) } }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { AxisGridLine().foregroundStyle(Look.line); AxisValueLabel().font(.caption2) }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

/// One month of a measure, day by day. A finger on it reads each day.
struct MonthChart: View {
    let metric: Metric
    let month: String
    let values: [(day: Int, value: Double)]
    let goal: Double?
    let usual: Double?
    @Binding var read: Int?

    var body: some View {
        let v = values.map(\.value), high = max(v.max() ?? 1, goal ?? 0), low = v.min() ?? 0
        let span = max(high - low, abs(high) * 0.05, 1)
        let bottom = metric.addsUp ? 0 : low - span * 0.3, top = metric.addsUp ? high * 1.08 : high + span * 0.3
        Chart {
            ForEach(values, id: \.day) { d in
                if metric.addsUp {
                    BarMark(x: .value("", d.day), y: .value("", d.value), width: .fixed(7)).cornerRadius(3)
                        .foregroundStyle(metric.tone(d.value, goal: goal, usual: usual).ring)
                } else {
                    LineMark(x: .value("", d.day), y: .value("", d.value)).foregroundStyle(Look.accent).lineStyle(StrokeStyle(lineWidth: 2.5))
                    PointMark(x: .value("", d.day), y: .value("", d.value)).symbolSize(22).foregroundStyle(Look.accent)
                }
            }
            if let line = goal ?? usual, line > bottom, line < top {
                RuleMark(y: .value("", line)).lineStyle(StrokeStyle(lineWidth: 1.2, dash: [5, 4])).foregroundStyle(Look.dim)
            }
            if let read, let d = values.first(where: { $0.day == read }) {
                RuleMark(x: .value("", read)).foregroundStyle(Look.ink.opacity(0.4))
                PointMark(x: .value("", read), y: .value("", d.value)).symbolSize(110).foregroundStyle(Look.ink)
            }
        }
        .chartXScale(domain: 0...(Month.days(month) + 1))
        .chartYScale(domain: bottom...top)
        .chartXAxis {
            AxisMarks(values: [1, 8, 15, 22, 29]) { AxisValueLabel().font(.caption2) }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { AxisGridLine().foregroundStyle(Look.line); AxisValueLabel().font(.caption2) }
        }
        .chartOverlay { proxy in
            GeometryReader { g in
                Rectangle().fill(.clear).contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 6).onChanged { at in
                        guard let frame = proxy.plotFrame, let day: Int = proxy.value(atX: at.location.x - g[frame].minX) else { return }
                        read = values.min { abs($0.day - day) < abs($1.day - day) }?.day
                    })
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

struct SeriesCard: View {
    let series: TestSeries

    var body: some View {
        let r = series.latest
        VStack(alignment: .leading, spacing: 6) {
            HStack { Text(series.name).font(.body.bold()); Spacer(); LevelPill(level: r.level) }
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(fmt(r.value)).font(.title2.bold()).monospacedDigit()
                Text(r.unit).font(.footnote).foregroundStyle(Look.dim)
                Spacer()
                Text(tr("Range ", "المدى ") + rangeText(r)).font(.footnote).foregroundStyle(Look.dim)
            }
            RangeBar(result: r)
            Text(Day.shown(r.date) + (series.previous.map { tr(" · before: ", " · السابق: ") + fmt($0.value) } ?? "")).font(.caption).foregroundStyle(Look.dim)
        }
        .card()
    }
}
