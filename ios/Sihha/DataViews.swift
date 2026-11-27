import SwiftUI
import UniformTypeIdentifiers

struct DataView: View {
    @EnvironmentObject private var data: HealthData
    @State private var status: String?
    @State private var busy = false
    @State private var importing = false

    var body: some View {
        let metrics = (AppleHealth.metrics + Metric.allCases.filter { !(data.cache[$0] ?? []).isEmpty && !AppleHealth.metrics.contains($0) })
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text(tr("Source: ", "المصدر: ") + AppleHealth.name).font(.headline)
                    Text(sourceLine).font(.footnote).foregroundStyle(.secondary)
                    HStack {
                        if AppleHealth.available {
                            Button {
                                Task { await sync() }
                            } label: {
                                Label(tr("Sync", "اجلب الآن"), systemImage: "arrow.triangle.2.circlepath")
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(busy)
                        }
                        Button(tr("Import file", "استيراد ملف")) { importing = true }
                            .buttonStyle(.bordered)
                    }
                    if busy { ProgressView() }
                    if let status { Text(status).font(.footnote) }
                }
                .padding(.vertical, 4)
            } footer: {
                Text(tr("A file is JSON {\"STEPS\": [{\"date\": \"2026-11-28\", \"value\": 8000}]} or CSV lines metric,date,value.",
                        "الملف JSON مثل {\"STEPS\": [{\"date\": \"2026-11-28\", \"value\": 8000}]} أو أسطر CSV بصيغة metric,date,value."))
            }
            Section {
                ForEach(metrics) { m in
                    let values = data.cache[m] ?? []
                    NavigationLink { MetricDetailView(metric: m) } label: {
                        HStack {
                            Image(systemName: m.symbol).foregroundStyle(brandGreen).frame(width: 28)
                            VStack(alignment: .leading) {
                                Text(m.label).font(.headline)
                                Text(weekLine(m, values)).font(.footnote).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if values.count > 1 { Bars(values: Array(values.suffix(7))).frame(width: 90, height: 32) }
                        }
                    }
                }
            }
        }
        .navigationTitle(tr("Data", "البيانات"))
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json, .commaSeparatedText, .plainText]) { result in
            importFile(result)
        }
    }

    private var sourceLine: String {
        if !AppleHealth.available {
            return tr("Apple Health is not available on this device. You can import a file.",
                      "Apple Health غير متاح على هذا الجهاز. يمكنك استيراد ملف.")
        }
        return data.syncedAt.isEmpty ? tr("Not synced yet.", "لم تُجلب البيانات بعد.") : tr("Last update: ", "آخر تحديث: ") + data.syncedAt
    }

    private func weekLine(_ m: Metric, _ values: [DayValue]) -> String {
        guard let w = weekMeans(values).0 else { return tr("No data yet", "لا بيانات بعد") }
        return tr("Week avg ", "متوسط الأسبوع ") + m.format(w) + " " + m.unit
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
            let text = try String(contentsOf: url, encoding: .utf8)
            let n = try data.importText(text)
            status = Lang.isArabic ? "استُورد \(n) قيمة" : "Imported \(n) values"
        } catch {
            status = error.localizedDescription
        }
    }
}

struct MetricDetailView: View {
    @EnvironmentObject private var data: HealthData
    let metric: Metric

    var body: some View {
        let values = data.cache[metric] ?? []
        let (now, before) = weekMeans(values)
        let all: Double? = values.isEmpty ? nil : values.map(\.value).reduce(0, +) / Double(values.count)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if values.isEmpty {
                    Text(tr("No data yet.", "لا بيانات بعد.")).foregroundStyle(.secondary)
                } else {
                    HStack(spacing: 10) {
                        summary(tr("This week", "هذا الأسبوع"), now)
                        summary(tr("Last week", "الأسبوع الماضي"), before)
                        summary(tr("30 days", "30 يومًا"), all)
                    }
                    Text(tr("Last 30 days", "آخر 30 يومًا")).font(.headline)
                    Bars(values: Array(values.suffix(30))).frame(height: 160)
                    Text(tr("By day", "يومًا بيوم")).font(.headline)
                    ForEach(Array(values.reversed().prefix(30)), id: \.date) { d in
                        HStack {
                            Text(d.date).foregroundStyle(.secondary)
                            Spacer()
                            Text(metric.format(d.value) + " " + metric.unit).fontWeight(.medium)
                        }
                    }
                }
            }
            .padding()
        }
        .navigationTitle(metric.label)
    }

    private func summary(_ label: String, _ v: Double?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Text(v.map { metric.format($0) } ?? "—").font(.title3.bold())
            Text(metric.unit).font(.caption2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }
}
