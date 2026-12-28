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
    @Published private(set) var goals = Goals()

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
        var goals = Goals()

        init(upcoming: [Upcoming], profile: MedicalProfile, cache: [String: [DayValue]], syncedAt: String, goals: Goals) {
            self.upcoming = upcoming; self.profile = profile; self.cache = cache; self.syncedAt = syncedAt; self.goals = goals
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            upcoming = (try? c.decode([Upcoming].self, forKey: .upcoming)) ?? []
            profile = (try? c.decode(MedicalProfile.self, forKey: .profile)) ?? MedicalProfile()
            cache = (try? c.decode([String: [DayValue]].self, forKey: .cache)) ?? [:]
            syncedAt = (try? c.decode(String.self, forKey: .syncedAt)) ?? ""
            goals = (try? c.decode(Goals.self, forKey: .goals)) ?? Goals()
        }
    }

    init() {
        load()
        #if DEBUG
        // the UI tests have no watch: they bring its days as text
        if let text = ProcessInfo.processInfo.environment["SIHHA_WATCH"] { _ = try? importText(text) }
        #endif
    }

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
        results = []; meds = []; upcoming = []; profile = MedicalProfile(); cache = [:]; syncedAt = ""; goals = Goals()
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
    func setGoals(_ g: Goals) { goals = g; saveWellness() }
    func setProfile(_ p: MedicalProfile) { profile = p; saveWellness() }

    func putSeries(_ data: [Metric: [DayValue]], stamp: String) {
        for (m, list) in data {
            var byDay = Dictionary((cache[m] ?? []).map { ($0.date, $0) }, uniquingKeysWith: { _, new in new })
            for d in list { byDay[d.date] = d }          // older days stay, so the months add up
            cache[m] = byDay.values.sorted { $0.date < $1.date }
        }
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
        putSeries(out, stamp: tr("file ", "ملف ") + Day.today)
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
            goals = file.goals
        }
    }

    private func saveHealth() {
        try? JSONEncoder().encode(HealthFile(results: results, meds: meds)).write(to: healthFile, options: .atomic)
    }

    private func saveWellness() {
        var c: [String: [DayValue]] = [:]
        for (m, v) in cache { c[m.rawValue] = v }
        let file = WellnessFile(upcoming: upcoming, profile: profile, cache: c, syncedAt: syncedAt, goals: goals)
        try? JSONEncoder().encode(file).write(to: wellnessFile, options: .atomic)
    }
}

struct SummaryPart {
    let title: String
    let lines: [String]
}

/// The visit summary without any model: what is out of range, what moved, what is taken, and the profile.
@MainActor
func summaryParts(_ data: HealthData) -> [SummaryPart] {
    let series = data.series(), p = data.profile
    func part(_ title: String, _ lines: [String]) -> SummaryPart { SummaryPart(title: title, lines: lines.isEmpty ? [tr("Nothing", "لا شيء")] : lines) }
    var parts = [
        part(tr("Out of range (latest)", "خارج المدى (آخر قيمة)"), series.filter { $0.latest.level == .low || $0.latest.level == .high }
            .map { "\($0.name): \(fmt($0.latest.value)) \($0.latest.unit) (\(rangeText($0.latest))) — \($0.latest.date)" }),
        part(tr("Changed 10% or more since last time", "تغيّر 10% أو أكثر منذ المرة السابقة"), series.compactMap { t in
            guard let before = t.previous, let c = t.change, abs(c) >= 10 else { return nil }
            return "\(t.name): \(fmt(before.value)) → \(fmt(t.latest.value)) \(t.latest.unit) (\(signed(c))%)"
        }),
        part(tr("Taking now", "أتناوله الآن"), data.meds.filter(\.active).map { m in [m.name + (m.dose.isEmpty ? "" : " " + m.dose), m.schedule].filter { !$0.isEmpty }.joined(separator: " — ") }),
    ]
    let profile = [(tr("Blood type", "فصيلة الدم"), p.bloodType), (tr("Conditions", "الحالات المرضية"), p.conditions), (tr("Allergies", "الحساسية"), p.allergies)]
        .filter { !$0.1.trimmingCharacters(in: .whitespaces).isEmpty }.map { "\($0.0): \($0.1)" }
    if !profile.isEmpty { parts.append(SummaryPart(title: tr("Medical profile", "الملف الطبي"), lines: profile)) }
    return parts
}

@MainActor
func ruleSummary(_ data: HealthData) -> String {
    summaryParts(data).map { p in ([p.title] + p.lines.map { "• " + $0 }).joined(separator: "\n") }.joined(separator: "\n\n")
}
