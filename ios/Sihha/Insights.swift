import Foundation

/// What the user aims for each day. The other measures are compared with the user's own usual, never with a medical limit.
struct Goals: Codable, Hashable {
    var steps = 10_000.0
    var sleep = 7.0
    var exercise = 30.0

    func of(_ m: Metric) -> Double? {
        switch m {
        case .steps: return steps
        case .sleep: return sleep
        case .exercise: return exercise
        default: return nil
        }
    }
}

func mean(_ v: [Double]) -> Double? { v.isEmpty ? nil : v.reduce(0, +) / Double(v.count) }

/// The mean of the four weeks before this one, or nil with less than a week of days in them.
func usual(_ list: [DayValue]) -> Double? {
    let today = Day.today
    let before = list.filter { (7..<35).contains(Day.between($0.date, today)) }.map(\.value)
    return before.count < 7 ? nil : mean(before)
}

extension Metric {
    /// Bars for what adds up over a day, a line for what is measured.
    var addsUp: Bool { self == .steps || self == .sleep || self == .exercise }

    func tone(_ v: Double, goal: Double?, usual: Double?) -> Tone {
        if let goal, goal > 0 { return v >= goal ? .good : v >= goal * 0.6 ? .near : .far }
        guard let usual, usual != 0 else { return .plain }
        return abs(v - usual) / abs(usual) <= 0.08 ? .good : .near
    }

    var unitText: String {
        guard Lang.isArabic else { return unit }
        switch self {
        case .steps: return "خطوة"
        case .sleep: return "ساعة"
        case .heart, .restingHeart: return "نبضة"
        case .exercise: return "دقيقة"
        case .stress: return "من 100"
        case .oxygen: return "%"
        case .breathing: return "نفس/د"
        case .skinTemp: return "°م"
        }
    }
}

/// One sentence about what moved most from the user's own usual this week. A fact from the data, not a judgement.
func changeFromUsual(_ cache: [Metric: [DayValue]]) -> String? {
    var known = false
    var top: (Metric, Double)?
    for m in Metric.allCases {
        guard let list = cache[m], let now = weekMeans(list).0, let base = usual(list), base != 0 else { continue }
        known = true
        let change = (now - base) / abs(base) * 100
        if abs(change) >= 10, abs(change) > abs(top?.1 ?? 0) { top = (m, change) }
    }
    guard known else { return nil }
    guard let (m, change) = top else { return tr("This week is close to your usual.", "أسبوعك قريب من معتادك.") }
    let p = String(format: "%.0f", abs(change))
    return change > 0 ? tr("\(m.en): \(p)% above your usual this week.", "\(m.label): أعلى من معتادك هذا الأسبوع بنسبة \(p)%.")
        : tr("\(m.en): \(p)% below your usual this week.", "\(m.label): أقل من معتادك هذا الأسبوع بنسبة \(p)%.")
}

/// A month as "YYYY-MM".
enum Month {
    static func name(_ key: String) -> String {
        guard let d = Day.date(key + "-01") else { return key }
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: Lang.isArabic ? "ar_SA@numbers=latn;calendar=gregorian" : "en_US")
        f.dateFormat = "LLLL yyyy"
        return f.string(from: d)
    }

    static func days(_ key: String) -> Int {
        guard let d = Day.date(key + "-01") else { return 30 }
        return Calendar(identifier: .gregorian).range(of: .day, in: .month, for: d)?.count ?? 30
    }

    /// Empty places before day 1, with the week starting on Sunday.
    static func lead(_ key: String) -> Int {
        guard let d = Day.date(key + "-01") else { return 0 }
        return Calendar(identifier: .gregorian).component(.weekday, from: d) - 1
    }

    static var weekdays: [String] {
        Lang.isArabic ? ["أحد", "اثنين", "ثلاثاء", "أربعاء", "خميس", "جمعة", "سبت"] : ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
    }
}

extension Day {
    /// "2026-12-28" as "28 Dec 2026", or «28 ديسمبر 2026».
    static func shown(_ text: String, year: Bool = true) -> String {
        guard let d = date(text) else { return text }
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: Lang.isArabic ? "ar_SA@numbers=latn;calendar=gregorian" : "en_US")
        f.dateFormat = Lang.isArabic ? (year ? "d MMMM yyyy" : "d MMMM") : (year ? "d MMM yyyy" : "d MMM")
        return f.string(from: d)
    }
}

/// «1 result, 2 results», and the Arabic forms of the number.
func counted(_ n: Int, _ en: String, _ enMany: String, _ one: String, _ two: String, _ few: String, _ many: String) -> String {
    guard Lang.isArabic else { return "\(n) \(n == 1 ? en : enMany)" }
    return n == 1 ? one : n == 2 ? two : (3...10).contains(n) ? "\(n) \(few)" : "\(n) \(many)"
}

func daysAway(_ due: String) -> String {
    let n = Day.between(Day.today, due)
    if n < 0 { return tr("overdue", "متأخر") }
    if n == 0 { return tr("today", "اليوم") }
    return tr("in ", "بعد ") + counted(n, "day", "days", "يوم", "يومين", "أيام", "يومًا")
}
