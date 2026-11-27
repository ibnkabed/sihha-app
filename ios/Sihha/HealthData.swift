import Foundation

/// Everything the app keeps, on this phone only: `health.json` (results and medications, the same shape as the
/// Android version's export) and `wellness.json` (follow-ups, the medical profile and the cached watch data).
@MainActor
final class HealthData: ObservableObject {
    @Published private(set) var results: [LabResult] = []
    @Published private(set) var meds: [Med] = []
    @Published private(set) var upcoming: [Upcoming] = []
    @Published private(set) var profile = MedicalProfile()
    @Published private(set) var cache: [Metric: [DayValue]] = [:]
    @Published private(set) var syncedAt = ""

    private let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    private var healthFile: URL { folder.appendingPathComponent("health.json") }
    private var wellnessFile: URL { folder.appendingPathComponent("wellness.json") }

    private struct HealthFile: Codable {
        var version = 1
        var results: [LabResult] = []
        var meds: [Med] = []

        init(results: [LabResult], meds: [Med]) { self.results = results; self.meds = meds }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            version = (try? c.decode(Int.self, forKey: .version)) ?? 1
            results = (try? c.decode([LabResult].self, forKey: .results)) ?? []
            meds = (try? c.decode([Med].self, forKey: .meds)) ?? []
        }
    }

    private struct WellnessFile: Codable {
        var upcoming: [Upcoming] = []
        var profile = MedicalProfile()
        var cache: [String: [DayValue]] = [:]
        var syncedAt = ""
    }

    init() { load() }

    // MARK: results and medications

    func series() -> [TestSeries] {
        let groups = Dictionary(grouping: results) { $0.test.trimmingCharacters(in: .whitespaces).lowercased() }
        let all = groups.values.map { list -> TestSeries in
            let sorted = list.sorted { $0.date < $1.date }
            return TestSeries(name: sorted[0].test.trimmingCharacters(in: .whitespaces), results: sorted)
        }
        return all.sorted { a, b in
            let fa = a.latest.level == .low || a.latest.level == .high
            let fb = b.latest.level == .low || b.latest.level == .high
            if fa != fb { return fa }
            return a.latest.date > b.latest.date
        }
    }

    func series(named name: String) -> TestSeries? {
        series().first { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }

    func add(_ r: LabResult) { results.append(r); saveHealth() }
    func remove(_ r: LabResult) { results.removeAll { $0.id == r.id }; saveHealth() }
    func add(_ m: Med) { meds.append(m); saveHealth() }
    func update(_ m: Med) {
        if let i = meds.firstIndex(where: { $0.id == m.id }) { meds[i] = m }
        saveHealth()
    }
    func remove(_ m: Med) { meds.removeAll { $0.id == m.id }; saveHealth() }

    func clear() {
        results = []; meds = []; upcoming = []; profile = MedicalProfile(); cache = [:]; syncedAt = ""
        saveHealth(); saveWellness()
    }

    func exportJSON() -> Data {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return (try? e.encode(HealthFile(results: results, meds: meds))) ?? Data()
    }

    func importJSON(_ data: Data) throws {
        let file = try JSONDecoder().decode(HealthFile.self, from: data)
        results = file.results
        meds = file.meds
        saveHealth()
    }

    // MARK: follow-ups, profile, watch data

    func add(_ u: Upcoming) { upcoming.append(u); saveWellness() }
    func update(_ u: Upcoming) {
        if let i = upcoming.firstIndex(where: { $0.id == u.id }) { upcoming[i] = u }
        saveWellness()
    }
    func remove(_ u: Upcoming) { upcoming.removeAll { $0.id == u.id }; saveWellness() }
    func setProfile(_ p: MedicalProfile) { profile = p; saveWellness() }

    func putSeries(_ data: [Metric: [DayValue]], stamp: String) {
        cache.merge(data) { _, new in new }
        syncedAt = stamp
        saveWellness()
    }

    /// Imports a JSON file {"metric": [{"date": "YYYY-MM-DD", "value": n}]} or CSV lines `metric,date,value`.
    func importText(_ text: String) throws -> Int {
        var out: [Metric: [DayValue]] = [:]
        func metric(_ key: String) -> Metric? {
            Metric.allCases.first { $0.rawValue.caseInsensitiveCompare(key) == .orderedSame || $0.en.caseInsensitiveCompare(key) == .orderedSame }
        }
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.hasPrefix("{") {
            guard let object = try JSONSerialization.jsonObject(with: Data(t.utf8)) as? [String: Any] else { return 0 }
            for (key, value) in object {
                guard let m = metric(key), let rows = value as? [[String: Any]] else { continue }
                for row in rows {
                    guard let date = row["date"] as? String, Day.date(date) != nil,
                          let v = (row["value"] as? NSNumber)?.doubleValue else { continue }
                    out[m, default: []].append(DayValue(date: date, value: v))
                }
            }
        } else {
            for line in t.split(whereSeparator: \.isNewline) {
                let p = line.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                guard p.count >= 3, let m = metric(p[0]), Day.date(p[1]) != nil, let v = Double(p[2]) else { continue }
                out[m, default: []].append(DayValue(date: p[1], value: v))
            }
        }
        var merged: [Metric: [DayValue]] = [:]
        for (m, list) in out {
            var byDay: [String: DayValue] = [:]
            for d in (cache[m] ?? []) + list { byDay[d.date] = d }
            merged[m] = byDay.values.sorted { $0.date < $1.date }
        }
        putSeries(merged, stamp: tr("file ", "ملف ") + Day.today)
        return out.values.reduce(0) { $0 + $1.count }
    }

    // MARK: files

    private func load() {
        if let data = try? Data(contentsOf: healthFile), let file = try? JSONDecoder().decode(HealthFile.self, from: data) {
            results = file.results
            meds = file.meds
        }
        if let data = try? Data(contentsOf: wellnessFile), let file = try? JSONDecoder().decode(WellnessFile.self, from: data) {
            upcoming = file.upcoming
            profile = file.profile
            var c: [Metric: [DayValue]] = [:]
            for (k, v) in file.cache { if let m = Metric(rawValue: k) { c[m] = v } }
            cache = c
            syncedAt = file.syncedAt
        }
    }

    private func saveHealth() {
        try? JSONEncoder().encode(HealthFile(results: results, meds: meds)).write(to: healthFile, options: .atomic)
    }

    private func saveWellness() {
        var c: [String: [DayValue]] = [:]
        for (m, v) in cache { c[m.rawValue] = v }
        let file = WellnessFile(upcoming: upcoming, profile: profile, cache: c, syncedAt: syncedAt)
        try? JSONEncoder().encode(file).write(to: wellnessFile, options: .atomic)
    }
}

/// The visit summary without any model: what is out of range, what moved, what is taken, and the profile.
@MainActor
func ruleSummary(_ data: HealthData) -> String {
    let series = data.series()
    let out = series.filter { $0.latest.level == .low || $0.latest.level == .high }
    let moved = series.filter { ($0.change.map { abs($0) >= 10 }) ?? false }
    let meds = data.meds.filter(\.active)
    let none = "• " + tr("Nothing", "لا شيء")
    var lines: [String] = [tr("Out of range (latest)", "خارج المدى (آخر قيمة)")]
    if out.isEmpty { lines.append(none) }
    for t in out { lines.append("• \(t.name): \(fmt(t.latest.value)) \(t.latest.unit) (\(rangeText(t.latest))) — \(t.latest.date)") }
    lines.append("")
    lines.append(tr("Changed 10% or more since last time", "تغيّر 10% أو أكثر منذ المرة السابقة"))
    if moved.isEmpty { lines.append(none) }
    for t in moved {
        if let p = t.previous, let c = t.change {
            lines.append("• \(t.name): \(fmt(p.value)) → \(fmt(t.latest.value)) \(t.latest.unit) (\(signed(c))%)")
        }
    }
    lines.append("")
    lines.append(tr("Taking now", "أتناوله الآن"))
    if meds.isEmpty { lines.append(none) }
    for m in meds { lines.append("• \(m.name) \(m.dose) — \(m.schedule)") }
    let p = data.profile
    let profile: [(String, String)] = [
        (tr("Blood type", "فصيلة الدم"), p.bloodType), (tr("Conditions", "الحالات المرضية"), p.conditions),
        (tr("Allergies", "الحساسية"), p.allergies),
    ].filter { !$0.1.trimmingCharacters(in: .whitespaces).isEmpty }
    if !profile.isEmpty {
        lines.append("")
        lines.append(tr("Medical profile", "الملف الطبي"))
        for (k, v) in profile { lines.append("• \(k): \(v)") }
    }
    return lines.joined(separator: "\n")
}
