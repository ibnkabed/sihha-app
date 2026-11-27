import Foundation

/// English or Arabic, following the phone's first language (the HUAWEI version does the same with its strings).
enum Lang {
    static let isArabic: Bool = (Locale.preferredLanguages.first ?? "en").hasPrefix("ar")
}

func tr(_ en: String, _ ar: String) -> String { Lang.isArabic ? ar : en }

/// Dates are kept as "YYYY-MM-DD" strings, as in the Android version's export file, so the two can exchange data.
enum Day {
    static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func string(_ date: Date) -> String { formatter.string(from: date) }
    static func date(_ text: String) -> Date? { formatter.date(from: text.trimmingCharacters(in: .whitespaces)) }
    static var today: String { string(Date()) }

    static func adding(_ days: Int, to text: String) -> String {
        guard let d = date(text), let n = Calendar.current.date(byAdding: .day, value: days, to: d) else { return text }
        return string(n)
    }

    static func between(_ from: String, _ to: String) -> Int {
        guard let a = date(from), let b = date(to) else { return 0 }
        return Calendar.current.dateComponents([.day], from: a, to: b).day ?? 0
    }
}

/// Reads a number typed with Western or Arabic digits and either decimal mark.
func parseNumber(_ text: String) -> Double? {
    var out = ""
    for scalar in text.trimmingCharacters(in: .whitespaces).unicodeScalars {
        switch scalar.value {
        case 0x0660...0x0669: out.append(String(scalar.value - 0x0660))
        case 0x06F0...0x06F9: out.append(String(scalar.value - 0x06F0))
        case 0x066B, 0x002C: out.append(".")
        default: out.unicodeScalars.append(scalar)
        }
    }
    return Double(out)
}

// MARK: - Lab results and medications

enum Level { case low, normal, high, unknown }

/// One lab value as printed on a report. Reference limits come from the user's own lab report.
struct LabResult: Identifiable, Codable, Hashable {
    var id = UUID().uuidString
    var test: String
    var value: Double
    var unit: String
    var low: Double?
    var high: Double?
    var date: String
    var note = ""

    init(test: String, value: Double, unit: String, low: Double?, high: Double?, date: String, note: String = "") {
        self.test = test; self.value = value; self.unit = unit; self.low = low; self.high = high; self.date = date; self.note = note
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(String.self, forKey: .id)) ?? UUID().uuidString
        test = try c.decode(String.self, forKey: .test)
        value = try c.decode(Double.self, forKey: .value)
        unit = (try? c.decode(String.self, forKey: .unit)) ?? ""
        low = try? c.decode(Double.self, forKey: .low)
        high = try? c.decode(Double.self, forKey: .high)
        date = try c.decode(String.self, forKey: .date)
        note = (try? c.decode(String.self, forKey: .note)) ?? ""
    }

    var level: Level {
        if low == nil && high == nil { return .unknown }
        if let low, value < low { return .low }
        if let high, value > high { return .high }
        return .normal
    }
}

struct Med: Identifiable, Codable, Hashable {
    var id = UUID().uuidString
    var name: String
    var dose: String
    var schedule: String
    var supplement: Bool
    var active = true

    init(name: String, dose: String, schedule: String, supplement: Bool) {
        self.name = name; self.dose = dose; self.schedule = schedule; self.supplement = supplement
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(String.self, forKey: .id)) ?? UUID().uuidString
        name = try c.decode(String.self, forKey: .name)
        dose = (try? c.decode(String.self, forKey: .dose)) ?? ""
        schedule = (try? c.decode(String.self, forKey: .schedule)) ?? ""
        supplement = (try? c.decode(Bool.self, forKey: .supplement)) ?? false
        active = (try? c.decode(Bool.self, forKey: .active)) ?? true
    }
}

/// Common tests with typical adult ranges, only to prefill the form; the user's own report always wins.
struct CatalogTest: Hashable {
    let name: String
    let unit: String
    let low: Double?
    let high: Double?
}

let catalog: [CatalogTest] = [
    .init(name: "Vitamin D (25-OH)", unit: "ng/mL", low: 30, high: 100),
    .init(name: "Vitamin B12", unit: "pg/mL", low: 200, high: 900),
    .init(name: "Ferritin", unit: "ng/mL", low: 30, high: 400),
    .init(name: "Hemoglobin", unit: "g/dL", low: 13.5, high: 17.5),
    .init(name: "HbA1c", unit: "%", low: 4.0, high: 5.6),
    .init(name: "Fasting glucose", unit: "mg/dL", low: 70, high: 99),
    .init(name: "LDL cholesterol", unit: "mg/dL", low: nil, high: 100),
    .init(name: "HDL cholesterol", unit: "mg/dL", low: 40, high: nil),
    .init(name: "Triglycerides", unit: "mg/dL", low: nil, high: 150),
    .init(name: "TSH", unit: "mIU/L", low: 0.4, high: 4.0),
    .init(name: "Creatinine", unit: "mg/dL", low: 0.7, high: 1.3),
    .init(name: "ALT", unit: "U/L", low: 7, high: 56),
    .init(name: "CRP", unit: "mg/L", low: nil, high: 5),
    .init(name: "Uric acid", unit: "mg/dL", low: 3.4, high: 7.0),
]

/// A test's history, oldest first.
struct TestSeries: Identifiable {
    let name: String
    let results: [LabResult]
    var id: String { name.lowercased() }
    var latest: LabResult { results[results.count - 1] }
    var previous: LabResult? { results.count > 1 ? results[results.count - 2] : nil }
    /// Percent change from the previous value, or nil with one value.
    var change: Double? {
        guard let p = previous, p.value != 0 else { return nil }
        return (latest.value - p.value) / abs(p.value) * 100
    }
}

func fmt(_ v: Double) -> String {
    if v == v.rounded() && abs(v) < 1e7 { return String(Int64(v)) }
    var s = String(format: "%.2f", v)
    while s.hasSuffix("0") { s.removeLast() }
    if s.hasSuffix(".") { s.removeLast() }
    return s
}

func signed(_ v: Double) -> String { (v > 0 ? "+" : "") + String(format: "%.0f", v) }

func rangeText(_ r: LabResult) -> String {
    switch (r.low, r.high) {
    case let (lo?, hi?): return "\(fmt(lo))–\(fmt(hi))"
    case let (lo?, nil): return "≥ \(fmt(lo))"
    case let (nil, hi?): return "≤ \(fmt(hi))"
    default: return "—"
    }
}

// MARK: - Watch data

/// The watch sections, as in the Android version.
enum Metric: String, CaseIterable, Identifiable, Codable {
    case steps = "STEPS", sleep = "SLEEP", heart = "HEART", restingHeart = "RESTING_HEART", exercise = "EXERCISE"
    case stress = "STRESS", oxygen = "OXYGEN", breathing = "BREATHING", skinTemp = "SKIN_TEMP"

    var id: String { rawValue }

    var en: String {
        switch self {
        case .steps: return "Steps"
        case .sleep: return "Sleep"
        case .heart: return "Heart rate"
        case .restingHeart: return "Resting heart rate"
        case .exercise: return "Exercise"
        case .stress: return "Stress"
        case .oxygen: return "Blood oxygen"
        case .breathing: return "Breathing rate"
        case .skinTemp: return "Skin temperature"
        }
    }

    var label: String {
        guard Lang.isArabic else { return en }
        switch self {
        case .steps: return "الخطوات"
        case .sleep: return "النوم"
        case .heart: return "القلب"
        case .restingHeart: return "نبض الراحة"
        case .exercise: return "التمارين"
        case .stress: return "التوتر"
        case .oxygen: return "الأكسجين"
        case .breathing: return "التنفس"
        case .skinTemp: return "حرارة الجلد"
        }
    }

    var unit: String {
        switch self {
        case .steps: return "steps"
        case .sleep: return "h"
        case .heart, .restingHeart: return "bpm"
        case .exercise: return "min"
        case .stress: return "score"
        case .oxygen: return "%"
        case .breathing: return "/min"
        case .skinTemp: return "°C"
        }
    }

    var symbol: String {
        switch self {
        case .steps: return "figure.walk"
        case .sleep: return "bed.double.fill"
        case .heart: return "heart.fill"
        case .restingHeart: return "waveform.path.ecg"
        case .exercise: return "dumbbell.fill"
        case .stress: return "brain.head.profile"
        case .oxygen: return "lungs.fill"
        case .breathing: return "wind"
        case .skinTemp: return "thermometer.medium"
        }
    }

    func format(_ v: Double) -> String {
        switch self {
        case .steps:
            let f = NumberFormatter()
            f.numberStyle = .decimal
            f.maximumFractionDigits = 0
            f.locale = Locale(identifier: "en_US")
            return f.string(from: NSNumber(value: v)) ?? String(Int(v))
        case .sleep: return String(format: "%d:%02d", Int(v), Int((v - Double(Int(v))) * 60))
        case .oxygen, .skinTemp, .breathing: return String(format: "%.1f", v)
        default: return String(format: "%.0f", v)
        }
    }
}

struct DayValue: Codable, Hashable {
    var date: String
    var value: Double
}

/// Follow-ups and re-tests the user plans («القادم»).
struct Upcoming: Identifiable, Codable, Hashable {
    var id = UUID().uuidString
    var title: String
    var due: String
    var note = ""
    var done = false

    init(title: String, due: String, note: String) { self.title = title; self.due = due; self.note = note }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(String.self, forKey: .id)) ?? UUID().uuidString
        title = try c.decode(String.self, forKey: .title)
        due = try c.decode(String.self, forKey: .due)
        note = (try? c.decode(String.self, forKey: .note)) ?? ""
        done = (try? c.decode(Bool.self, forKey: .done)) ?? false
    }
}

/// The medical profile («الملف الطبي»).
struct MedicalProfile: Codable, Hashable {
    var bloodType = ""
    var conditions = ""
    var allergies = ""
    var doctors = ""
    var notes = ""
}

/// Mean of the last 7 days and of the 7 before, for the home cards.
func weekMeans(_ list: [DayValue]) -> (Double?, Double?) {
    let today = Day.today
    let thisWeek = list.filter { Day.between($0.date, today) < 7 && Day.between($0.date, today) >= 0 }.map(\.value)
    let lastWeek = list.filter { Day.between($0.date, today) >= 7 && Day.between($0.date, today) < 14 }.map(\.value)
    func mean(_ v: [Double]) -> Double? { v.isEmpty ? nil : v.reduce(0, +) / Double(v.count) }
    return (mean(thisWeek), mean(lastWeek))
}
