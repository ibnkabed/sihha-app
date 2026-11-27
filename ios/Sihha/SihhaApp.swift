import SwiftUI

@main
struct SihhaApp: App {
    @StateObject private var data = HealthData()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(data)
                .environment(\.layoutDirection, Lang.isArabic ? .rightToLeft : .leftToRight)
                .tint(brandGreen)
        }
    }
}

enum AppTab: Hashable { case home, results, data, meds, more }

struct RootView: View {
    @State private var tab: AppTab = .home

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack { HomeView(tab: $tab) }
                .tabItem { Label(tr("Home", "الرئيسية"), systemImage: "house.fill") }.tag(AppTab.home)
            NavigationStack { ResultsView() }
                .tabItem { Label(tr("Results", "التحاليل"), systemImage: "testtube.2") }.tag(AppTab.results)
            NavigationStack { DataView() }
                .tabItem { Label(tr("Data", "البيانات"), systemImage: "waveform.path.ecg") }.tag(AppTab.data)
            NavigationStack { MedsView() }
                .tabItem { Label(tr("Meds", "الأدوية"), systemImage: "pills.fill") }.tag(AppTab.meds)
            NavigationStack { MoreView() }
                .tabItem { Label(tr("More", "المزيد"), systemImage: "line.3.horizontal") }.tag(AppTab.more)
        }
    }
}

/// A section heading with an optional link on the far side.
struct SectionHeader: View {
    let title: String
    var action: String?
    var onAction: () -> Void = {}

    var body: some View {
        HStack {
            Text(title).font(.title3.bold())
            Spacer()
            if let action { Button(action, action: onAction).font(.subheadline) }
        }
        .padding(.top, 8)
    }
}

struct CardBox<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }
}

// MARK: - Home

struct HomeView: View {
    @EnvironmentObject private var data: HealthData
    @Binding var tab: AppTab

    var body: some View {
        let series = data.series()
        let flagged = series.filter { $0.latest.level == .low || $0.latest.level == .high }
        let shown = [Metric.steps, .sleep, .restingHeart, .exercise].filter { !(data.cache[$0] ?? []).isEmpty }
        let due = data.upcoming.filter { !$0.done }.sorted { $0.due < $1.due }.prefix(3)
        let meds = data.meds.filter(\.active)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(tr("The latest from every section", "أحدث ما في الأقسام")).foregroundStyle(.secondary)

                SectionHeader(title: tr("This week", "بيانات الأسبوع"), action: tr("All data", "كل البيانات")) { tab = .data }
                if shown.isEmpty {
                    Button { tab = .data } label: {
                        CardBox { Text(tr("Connect your watch data in the Data tab.", "اربط بيانات ساعتك من قسم البيانات.")) }
                    }
                    .buttonStyle(.plain)
                } else {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        ForEach(shown) { m in
                            Button { tab = .data } label: { WeekTile(metric: m, values: data.cache[m] ?? []) }
                                .buttonStyle(.plain)
                        }
                    }
                }

                SectionHeader(title: tr("Needs attention", "يحتاج انتباهك"), action: tr("All results", "كل التحاليل")) { tab = .results }
                if flagged.isEmpty {
                    Text(tr("No result outside its range.", "لا نتيجة خارج مداها.")).foregroundStyle(.secondary)
                }
                ForEach(flagged.prefix(4)) { s in
                    NavigationLink { TestView(name: s.name) } label: { SeriesCard(series: s) }.buttonStyle(.plain)
                }

                SectionHeader(title: tr("Coming up", "القادم"), action: tr("Plan", "خطّط")) { tab = .more }
                if due.isEmpty {
                    Text(tr("No follow-up planned.", "لا متابعة مخطّطة.")).foregroundStyle(.secondary)
                }
                ForEach(Array(due)) { u in
                    let days = Day.between(Day.today, u.due)
                    CardBox {
                        HStack {
                            Image(systemName: "calendar").foregroundStyle(brandGreen)
                            VStack(alignment: .leading) {
                                Text(u.title).font(.headline)
                                Text(u.due).font(.caption)
                            }
                            Spacer()
                            Text(days < 0 ? tr("overdue", "متأخر") : (Lang.isArabic ? "بعد \(days) يوم" : "in \(days) d"))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(days < 0 ? brandRed : brandGreen)
                        }
                    }
                }

                SectionHeader(title: tr("Taking now", "أتناوله الآن"), action: tr("Meds", "الأدوية")) { tab = .meds }
                if meds.isEmpty { Text(tr("Nothing yet.", "لا شيء بعد.")).foregroundStyle(.secondary) }
                ForEach(meds) { m in Text("• \(m.name) \(m.dose) — \(m.schedule)") }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(tr("At a glance", "نظرة سريعة"))
    }
}

struct WeekTile: View {
    let metric: Metric
    let values: [DayValue]

    var body: some View {
        let (now, before) = weekMeans(values)
        CardBox {
            VStack(alignment: .leading, spacing: 4) {
                Label(metric.label, systemImage: metric.symbol).font(.footnote).foregroundStyle(.secondary)
                Text(now.map { metric.format($0) } ?? "—").font(.title2.bold())
                Text(metric.unit + " · " + tr("7-day avg", "متوسط 7 أيام")).font(.caption2).foregroundStyle(.secondary)
                if let now, let before, before != 0 {
                    let ch = (now - before) / before * 100
                    Text((ch >= 0 ? "▲ " : "▼ ") + String(format: "%.0f%%", abs(ch))).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }
}
