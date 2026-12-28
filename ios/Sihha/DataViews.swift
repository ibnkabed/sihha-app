import SwiftUI
import UniformTypeIdentifiers

/// One measure, one month: the number, its chart, and a calendar with a ring for every day.
struct DataView: View {
    @EnvironmentObject private var data: HealthData
    @EnvironmentObject private var way: Way
    @State private var month = ""
    @State private var day: Int?
    @State private var status = ""
    @State private var busy = false
    @State private var importing = false

    private var measures: [Metric] { Metric.allCases.filter { !(data.cache[$0] ?? []).isEmpty } }
    private var allMonths: [String] { Array(Set(data.cache.values.joined().map { String($0.date.prefix(7)) })).sorted() }

    var body: some View {
        let known = measures, months = allMonths
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if known.isEmpty {
                    EmptyCard(symbol: "chart.xyaxis.line", title: tr("Every day in one place", "كل يوم في مكان واحد"),
                              text: tr("Bring your data from Apple Health, or from a file. It stays on this phone.", "اجلب بياناتك من Apple Health أو من ملف، وتبقى في هذا الجوال."))
                } else {
                    let metric = known.contains(way.metric) ? way.metric : known[0]
                    let shown = months.contains(month) ? month : months[months.count - 1]
                    chips(known, metric)
                    switcher(months, shown)
                    MonthCard(metric: metric, month: shown, list: data.cache[metric] ?? [], goal: data.goals.of(metric), day: $day)
                }
                source
            }
            .padding(.horizontal, 16).padding(.bottom, 20)
        }
        .background(Look.page)
        .navigationTitle(tr("Data", "البيانات"))
        .onChange(of: way.metric) { day = nil }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json, .commaSeparatedText, .plainText]) { importFile($0) }
    }

    private func chips(_ known: [Metric], _ chosen: Metric) -> some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(known) { m in
                        Button { way.metric = m } label: {
                            Label(m.label, systemImage: m.symbol).font(.subheadline.weight(m == chosen ? .semibold : .regular))
                                .foregroundStyle(m == chosen ? Look.onAccent : Look.dim)
                                .padding(.horizontal, 14).frame(minHeight: 44)
                                .background(m == chosen ? Look.accent : Look.card, in: Capsule())
                                .overlay(Capsule().strokeBorder(m == chosen ? .clear : Look.line))
                        }
                        .buttonStyle(.plain).id(m).accessibilityIdentifier("metric-\(m.rawValue)")
                        .accessibilityAddTraits(m == chosen ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.horizontal, -16)
            .onAppear { reader.scrollTo(chosen, anchor: .center) }
            .onChange(of: chosen) { _, m in withAnimation { reader.scrollTo(m, anchor: .center) } }
        }
    }

    private func switcher(_ months: [String], _ shown: String) -> some View {
        let at = months.firstIndex(of: shown) ?? 0
        return HStack {
            step("chevron.backward", tr("Previous month", "الشهر السابق"), at > 0 ? months[at - 1] : nil)
            Spacer()
            Text(Month.name(shown)).font(.headline)
            Spacer()
            step("chevron.forward", tr("Next month", "الشهر التالي"), at + 1 < months.count ? months[at + 1] : nil)
        }
    }

    private func step(_ symbol: String, _ name: String, _ to: String?) -> some View {
        Button { if let to { month = to; day = nil } } label: {
            Image(systemName: symbol).font(.body.weight(.semibold)).frame(width: 44, height: 44)
                .background(Look.card, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Look.line))
        }
        .buttonStyle(.plain).disabled(to == nil).opacity(to == nil ? 0.35 : 1).accessibilityLabel(name)
    }

    private var source: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 11) {
                RoundIcon(symbol: "arrow.triangle.2.circlepath")
                VStack(alignment: .leading, spacing: 2) {
                    Text(AppleHealth.name).font(.body.weight(.semibold))
                    Text(sourceLine).font(.footnote).foregroundStyle(Look.dim)
                }
            }
            HStack(spacing: 8) {
                if AppleHealth.available {
                    Button { Task { await sync() } } label: { if busy { ProgressView().tint(Look.onAccent) } else { Text(tr("Sync", "اجلب الآن")) } }
                        .buttonStyle(MainButton()).disabled(busy).accessibilityIdentifier("sync")
                }
                Button(tr("Import file", "استيراد ملف")) { importing = true }.buttonStyle(MainButton(quiet: true))
            }
            if !status.isEmpty { Text(status).font(.footnote) }
            Text(tr("A file has lines of metric,date,value, like STEPS,2026-11-28,8000.", "الملف أسطر بصيغة metric,date,value مثل STEPS,2026-11-28,8000.")).font(.caption).foregroundStyle(Look.dim)
        }
        .card()
    }

    private var sourceLine: String {
        if !AppleHealth.available { return tr("Not on this device. You can import a file.", "غير متاح على هذا الجهاز. يمكنك استيراد ملف.") }
        return data.syncedAt.isEmpty ? tr("Not synced yet", "لم تُجلب البيانات بعد") : tr("Last update: ", "آخر تحديث: ") + data.syncedAt
    }

    private func sync() async {
        busy = true
        defer { busy = false }
        do {
            let n = try await AppleHealth.syncAll(into: data)
            status = n == 0
                ? tr("No data came back. Check the access in Settings › Health › Data Access & Devices › Sihha.",
                     "لم تصل بيانات. راجع الصلاحية في الإعدادات › الصحة › الوصول إلى البيانات والأجهزة › Sihha.")
                : tr("Updated", "تحدّثت البيانات")
        } catch {
            status = tr("Access was not granted: ", "لم تُمنح الصلاحية: ") + error.localizedDescription
        }
    }

    private func importFile(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            let n = try data.importText(String(contentsOf: url, encoding: .utf8))
            status = tr("Imported ", "استُوردت ") + counted(n, "value", "values", "قيمة واحدة", "قيمتان", "قيم", "قيمة")
        } catch {
            status = error.localizedDescription
        }
    }
}

private struct MonthCard: View {
    let metric: Metric
    let month: String
    let list: [DayValue]
    let goal: Double?
    @Binding var day: Int?

    var body: some View {
        let values = list.filter { $0.date.hasPrefix(month) }.compactMap { d in Int(d.date.suffix(2)).map { (day: $0, value: d.value) } }.sorted { $0.day < $1.day }
        let base = goal == nil ? usual(list) : nil
        VStack(alignment: .leading, spacing: 12) {
            if values.isEmpty {
                Text(tr("No data in this month", "لا بيانات في هذا الشهر")).foregroundStyle(Look.dim).frame(maxWidth: .infinity, minHeight: 160)
            } else {
                head(values)
                MonthChart(metric: metric, month: month, values: values, goal: goal, usual: base, read: $day).frame(height: 176)
                if goal != nil || base != nil {
                    Text(goal != nil ? tr("The dashed line is your goal.", "الخط المتقطع هدفك.") : tr("The dashed line is your usual.", "الخط المتقطع معتادك.")).font(.caption).foregroundStyle(Look.dim)
                }
                tiles(values)
                calendar(values, base)
            }
        }
        .card()
    }

    private func head(_ values: [(day: Int, value: Double)]) -> some View {
        let average = mean(values.map(\.value)) ?? 0, one = values.first { $0.day == day }, v = one?.value ?? average
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 11) {
                RoundIcon(symbol: metric.symbol)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text(metric.format(v)).font(.title.bold()).monospacedDigit().accessibilityIdentifier("bigNumber")
                        Text(metric.unitText).font(.footnote).foregroundStyle(Look.dim)
                    }
                    Text(one.map { Day.shown(month + String(format: "-%02d", $0.day)) } ?? tr("Daily average", "المتوسط اليومي")).font(.footnote).foregroundStyle(Look.dim)
                }
            }
            if let goal, goal > 0 {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Look.track)
                        Capsule().fill(metric.tone(v, goal: goal, usual: nil).ring).frame(width: g.size.width * min(v / goal, 1))
                    }
                }
                .frame(height: 7)
                let met = values.filter { $0.value >= goal }.count
                Text(tr("Goal \(metric.format(goal)) met on \(met) of \(values.count) days", "بلغت هدف \(metric.format(goal)) في \(met) من \(values.count) يومًا")).font(.footnote).foregroundStyle(Look.dim)
            }
        }
    }

    private func tiles(_ values: [(day: Int, value: Double)]) -> some View {
        let high = values.max { $0.value < $1.value }, low = values.min { $0.value < $1.value }
        return HStack(spacing: 6) {
            tile(tr("Average", "المتوسط"), mean(values.map(\.value)), day == nil) { day = nil }
            tile(tr("Highest", "الأعلى"), high?.value, day != nil && day == high?.day) { day = high?.day }
            tile(tr("Lowest", "الأدنى"), low?.value, day != nil && day == low?.day) { day = low?.day }
        }
    }

    private func tile(_ title: String, _ v: Double?, _ on: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.caption).foregroundStyle(Look.dim)
                Text(v.map { metric.format($0) } ?? "—").font(.callout.bold()).monospacedDigit()
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 10).padding(.vertical, 8)
            .background(Look.inner, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(on ? Look.accent : .clear, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
    }

    private func calendar(_ values: [(day: Int, value: Double)], _ base: Double?) -> some View {
        let byDay = Dictionary(values.map { ($0.day, $0.value) }, uniquingKeysWith: { _, new in new })
        let high = values.map(\.value).max() ?? 1
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 2) {
            ForEach(Month.weekdays, id: \.self) { Text($0).font(.caption2).foregroundStyle(Look.dim).lineLimit(1).minimumScaleFactor(0.7) }
            ForEach(0..<Month.lead(month), id: \.self) { _ in Color.clear.frame(height: 42) }
            ForEach(1...Month.days(month), id: \.self) { d in
                if let v = byDay[d] {
                    Button { day = day == d ? nil : d } label: {
                        ZStack {
                            Ring(share: goal.map { v / $0 } ?? (metric.addsUp ? v / high : 1), color: metric.tone(v, goal: goal, usual: base).ring, width: 3.5)
                            Text(String(d)).font(.caption).monospacedDigit()
                        }
                        .frame(width: 36, height: 36).frame(maxWidth: .infinity, minHeight: 42)
                        .background(day == d ? Look.inner : .clear, in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("day-\(d)")
                    .accessibilityLabel("\(Day.shown(month + String(format: "-%02d", d), year: false)): \(metric.format(v)) \(metric.unitText)")
                } else {
                    Text(String(d)).font(.caption).foregroundStyle(Look.dim.opacity(0.6)).frame(height: 42)
                }
            }
        }
    }
}
