import SwiftUI
import UIKit

/// Sihha's own colours, light and dark.
enum Look {
    private static func pair(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(UIColor { traits in
            let v = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
        })
    }

    static let page = pair(0xF2F7F5, 0x06120F)
    static let card = pair(0xFFFFFF, 0x0E1D1A)
    static let inner = pair(0xEAF2EF, 0x152723)
    static let line = pair(0xD9E6E1, 0x1F3631)
    static let ink = pair(0x10211C, 0xF1FBF8)
    static let dim = pair(0x566B64, 0xA3B8B2)
    static let accent = pair(0x0E8A63, 0x34D399)
    static let onAccent = pair(0xFFFFFF, 0x03211C)
    static let track = pair(0xDFE9E5, 0x22332F)
    static let band = pair(0xA9D48A, 0x3F6A1C)
    // text
    static let good = pair(0x3F7A12, 0x9CCC55)
    static let warn = pair(0x8A5B00, 0xF2C94C)
    static let bad = pair(0xC23B39, 0xFF8F8D)
    // rings, dots and bars
    static let ringGood = pair(0x5E9A1E, 0x639922)
    static let ringNear = pair(0xD99A00, 0xF2C94C)
    static let ringFar = pair(0xD64545, 0xE24B4A)
}

enum Tone {
    case good, near, far, plain

    var ring: Color {
        switch self {
        case .good: return Look.ringGood
        case .near: return Look.ringNear
        case .far: return Look.ringFar
        case .plain: return Look.accent
        }
    }
}

func levelColor(_ l: Level) -> Color {
    switch l {
    case .low, .high: return Look.bad
    case .normal: return Look.good
    case .unknown: return Look.dim
    }
}

func levelText(_ l: Level) -> String {
    switch l {
    case .low: return tr("Low", "منخفض")
    case .high: return tr("High", "مرتفع")
    case .normal: return tr("In range", "ضمن المدى")
    case .unknown: return tr("No range", "بلا مدى")
    }
}

extension View {
    /// Sihha's card: flat, with a thin line around it.
    func card(_ padding: CGFloat = 14) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Look.card, in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Look.line))
    }

    /// A list or a form on Sihha's page colour.
    func flat() -> some View { scrollContentBackground(.hidden).background(Look.page) }
}

struct Pill: View {
    let text: String
    var color = Look.dim

    var body: some View {
        Text(text).font(.caption.weight(.semibold)).lineLimit(1).fixedSize()
            .foregroundStyle(color)
            .padding(.horizontal, 9).padding(.vertical, 3)
            .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
    }
}

struct LevelPill: View {
    let level: Level

    var body: some View {
        Pill(text: (level == .high ? "↑ " : level == .low ? "↓ " : "") + levelText(level), color: levelColor(level))
    }
}

struct RoundIcon: View {
    let symbol: String
    var color = Look.accent

    var body: some View {
        Image(systemName: symbol).font(.system(size: 16, weight: .semibold)).foregroundStyle(color)
            .frame(width: 38, height: 38).background(color.opacity(0.14), in: Circle())
    }
}

struct Ring: View {
    let share: Double
    let color: Color
    var width: CGFloat = 5

    var body: some View {
        ZStack {
            Circle().stroke(Look.track, lineWidth: width)
            Circle().trim(from: 0, to: min(max(share, 0), 1))
                .stroke(color, style: StrokeStyle(lineWidth: width, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(width / 2)
    }
}

/// Where a value sits against the lab's own range: the range in green, the value as a dot.
struct RangeBar: View {
    let result: LabResult

    var body: some View {
        if let s = RangeScale(result) {
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Look.track).frame(height: 8)
                    Capsule().fill(Look.band).frame(width: max(g.size.width * (s.to - s.from), 8), height: 8).offset(x: g.size.width * s.from)
                    Circle().fill(result.level == .normal ? Look.ringGood : Look.ringFar)
                        .overlay(Circle().strokeBorder(Look.card, lineWidth: 2.5))
                        .frame(width: 18, height: 18).offset(x: g.size.width * s.dot - 9)
                }
                .frame(height: 18)
            }
            .frame(height: 18)
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityHidden(true)
        }
    }
}

struct RangeScale {
    let from, to, dot: Double

    init?(_ r: LabResult) {
        guard r.low != nil || r.high != nil else { return nil }
        let v = r.value, lo = r.low ?? r.high!, hi = r.high ?? r.low!
        let span = r.low != nil && r.high != nil && hi > lo ? hi - lo : max(abs(lo) * 0.6, abs(v - lo), 0.001)
        let start = min(v, lo) - span * 0.35, end = max(v, hi) + span * 0.35, all = end - start
        from = r.low == nil ? 0 : (lo - start) / all
        to = r.high == nil ? 1 : (hi - start) / all
        dot = min(max((v - start) / all, 0.03), 0.97)
    }
}

/// Two to four choices side by side.
struct Segments<T: Hashable>: View {
    let items: [(T, String)]
    @Binding var chosen: T

    var body: some View {
        HStack(spacing: 3) {
            ForEach(items, id: \.0) { value, title in
                Button { chosen = value } label: {
                    Text(title).font(.subheadline.weight(chosen == value ? .semibold : .regular)).lineLimit(1).minimumScaleFactor(0.8)
                        .foregroundStyle(chosen == value ? Look.onAccent : Look.dim)
                        .frame(maxWidth: .infinity, minHeight: 42)
                        .background(chosen == value ? Look.accent : .clear, in: RoundedRectangle(cornerRadius: 11))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(chosen == value ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Look.card, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Look.line))
    }
}

struct MainButton: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    var quiet = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline)
            .foregroundStyle(quiet ? Look.ink : Look.onAccent)
            .padding(.horizontal, 16).frame(maxWidth: .infinity, minHeight: 48)
            .background(quiet ? Look.inner : Look.accent, in: RoundedRectangle(cornerRadius: 14))
            .opacity(!enabled ? 0.45 : configuration.isPressed ? 0.75 : 1)
    }
}

/// A page with nothing in it yet: what it is for, and the first step.
struct EmptyCard: View {
    let symbol: String
    let title: String
    let text: String
    var button = ""
    var action: () -> Void = {}

    var body: some View {
        VStack(spacing: 10) {
            RoundIcon(symbol: symbol).scaleEffect(1.4).padding(.bottom, 8)
            Text(title).font(.title3.bold()).multilineTextAlignment(.center)
            Text(text).font(.subheadline).foregroundStyle(Look.dim).multilineTextAlignment(.center)
            if !button.isEmpty { Button(button, action: action).buttonStyle(MainButton()).padding(.top, 8) }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .card()
    }
}

/// Rows in one card, with a line between them.
struct Rows<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .background(Look.card)
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Look.line))
    }
}

struct RowLine: View {
    let symbol: String
    var color = Look.accent
    let title: String
    var text = ""
    var first = false

    var body: some View {
        HStack(spacing: 12) {
            RoundIcon(symbol: symbol, color: color)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold)).foregroundStyle(Look.ink)
                if !text.isEmpty { Text(text).font(.footnote).foregroundStyle(Look.dim) }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 6)
            Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(Look.dim)
        }
        .padding(.horizontal, 13).padding(.vertical, 11)
        .overlay(alignment: .top) { if !first { Rectangle().fill(Look.line).frame(height: 1) } }
        .contentShape(Rectangle())
    }
}
