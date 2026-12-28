import SwiftUI

@main
struct SihhaApp: App {
    @StateObject private var data = HealthData()

    /// The phone's own look; the UI tests ask for the dark one by name.
    private static var look: ColorScheme? {
        #if DEBUG
        if ProcessInfo.processInfo.environment["SIHHA_DARK"] != nil { return .dark }
        #endif
        return nil
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(data)
                .environment(\.layoutDirection, Lang.isArabic ? .rightToLeft : .leftToRight)
                .environment(\.locale, Locale(identifier: Lang.isArabic ? "ar_SA@numbers=latn;calendar=gregorian" : "en_US"))
                .preferredColorScheme(Self.look)
                .tint(Look.accent)
                .foregroundStyle(Look.ink)
        }
    }
}

enum AppTab: Hashable { case today, data, results, meds, more }

/// Where the app stands: any page can send the user to another one.
@MainActor
final class Way: ObservableObject {
    @Published var tab: AppTab = .today
    @Published var metric: Metric = .steps
    @Published var results: ResultsView.Part?
    @Published var visit = false
}

struct RootView: View {
    @StateObject private var way = Way()

    var body: some View {
        TabView(selection: $way.tab) {
            page(TodayView(), tr("Today", "اليوم"), "heart.text.square.fill", .today)
            page(DataView(), tr("Data", "البيانات"), "chart.xyaxis.line", .data)
            page(ResultsView(), tr("Results", "التحاليل"), "testtube.2", .results)
            page(MedsView(), tr("Meds", "الأدوية"), "pills.fill", .meds)
            page(MoreView(), tr("More", "المزيد"), "ellipsis.circle.fill", .more)
        }
        .environmentObject(way)
    }

    private func page(_ view: some View, _ title: String, _ symbol: String, _ tab: AppTab) -> some View {
        NavigationStack { view.background(Look.page) }
            .toolbarBackground(Look.card, for: .tabBar)
            .toolbarBackground(.visible, for: .tabBar)
            .tabItem { Label(title, systemImage: symbol) }.tag(tab)
    }
}

// MARK: - Today

struct TodayView: View {
    @EnvironmentObject private var data: HealthData
    @EnvironmentObject private var way: Way

    var body: some View {
        let series = data.series()
        let outside = series.filter { $0.latest.level == .low || $0.latest.level == .high }
        let shown = Metric.allCases.filter { weekMeans(data.cache[$0] ?? []).0 != nil }
        let due = data.upcoming.filter { !$0.done }.sorted { $0.due < $1.due }
        let taking = data.meds.filter(\.active)
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                heading(tr("Your week", "أسبوعك"), tr("the last 7 days", "آخر 7 أيام"))
                if shown.isEmpty {
                    EmptyCard(symbol: "applewatch", title: tr("Your watch data goes here", "هنا بيانات ساعتك"),
                              text: tr("Steps, sleep, heart rate and more, from Apple Health or a file.", "الخطوات والنوم والنبض وغيرها، من Apple Health أو من ملف."),
                              button: tr("Bring my data", "اجلب بياناتي")) { way.tab = .data }
                } else {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        ForEach(shown) { m in
                            Button { way.metric = m; way.tab = .data } label: { Gauge(metric: m, values: data.cache[m] ?? [], goal: data.goals.of(m)) }
                                .buttonStyle(.plain).accessibilityIdentifier("gauge-\(m.rawValue)")
                        }
                    }
                    if let note = changeFromUsual(data.cache) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(note).font(.subheadline.weight(.semibold))
                            Text(tr("From your own data. It is not a diagnosis.", "من بياناتك أنت، وليس تشخيصًا.")).font(.caption).foregroundStyle(Look.dim)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading).padding(13)
                        .background(Look.inner, in: RoundedRectangle(cornerRadius: 14))
                    }
                }

                if !outside.isEmpty {
                    heading(tr("Outside your lab's range", "خارج مدى مختبرك"), counted(outside.count, "test", "tests", "تحليل واحد", "تحليلان", "تحاليل", "تحليلًا"))
                    ForEach(outside.prefix(3)) { s in
                        NavigationLink { TestView(name: s.name) } label: { SeriesCard(series: s) }.buttonStyle(.plain)
                    }
                }

                heading(tr("Quick look", "نظرة سريعة"), "")
                Rows {
                    row("testtube.2", tr("Results", "التحاليل"),
                        series.isEmpty ? tr("Add the values from your last lab report", "أضف قيم آخر تقرير")
                            : counted(series.count, "test", "tests", "تحليل واحد", "تحليلان", "تحاليل", "تحليلًا") + (outside.isEmpty ? (series.count == 1 ? tr(", in range", "، ضمن المدى") : tr(", all in range", "، كلها ضمن المدى")) : tr(", \(outside.count) outside the range", "، منها \(outside.count) خارج المدى")),
                        true) { way.results = .all; way.tab = .results }
                    row("calendar", tr("Coming up", "القادم"), due.first.map { "\($0.title) · \(daysAway($0.due))" } ?? tr("No test or visit planned", "لا فحص ولا زيارة مخططة")) { way.results = .next; way.tab = .results }
                    row("pills.fill", tr("Taking now", "أتناوله الآن"),
                        taking.isEmpty ? tr("Nothing yet", "لا شيء بعد") : taking.map(\.name).joined(separator: tr(", ", "، "))) { way.tab = .meds }
                    row("doc.text.fill", tr("Summary for your doctor", "ملخص لطبيبك"), tr("Ready to show or share", "جاهز للعرض أو المشاركة")) { way.visit = true; way.tab = .more }
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 20)
        }
        .background(Look.page)
        .navigationTitle(tr("Sihha", "صحة"))
    }

    private func heading(_ title: String, _ small: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title).font(.headline)
            Text(small).font(.footnote).foregroundStyle(Look.dim)
        }
        .padding(.top, 10)
    }

    private func row(_ symbol: String, _ title: String, _ text: String, _ first: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) { RowLine(symbol: symbol, title: title, text: text, first: first) }.buttonStyle(.plain)
    }
}

/// A ring for the week: how near the goal, or how near the user's own usual.
struct Gauge: View {
    let metric: Metric
    let values: [DayValue]
    let goal: Double?

    var body: some View {
        let now = weekMeans(values).0 ?? 0, base = usual(values)
        let text = metric.format(now)
        HStack(spacing: 9) {
            ZStack {
                Ring(share: goal.map { now / $0 } ?? 1, color: metric.tone(now, goal: goal, usual: base).ring)
                Text(text).font(.system(size: text.count > 4 ? 13 : 16, weight: .bold)).monospacedDigit().minimumScaleFactor(0.7).lineLimit(1).padding(.horizontal, 7)
            }
            .frame(width: 62, height: 62)
            VStack(alignment: .leading, spacing: 1) {
                Text(metric.label).font(.footnote.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.85)
                Text(metric.addsUp ? tr("\(metric.unitText) a day", "\(metric.unitText) يوميًا") : metric.unitText).font(.caption2).foregroundStyle(Look.dim)
                if let goal {
                    Text(tr("goal ", "الهدف ") + metric.format(goal)).font(.caption2).foregroundStyle(Look.dim)
                } else if let base {
                    Text(tr("usual ", "المعتاد ") + metric.format(base)).font(.caption2).foregroundStyle(Look.dim)
                }
            }
            Spacer(minLength: 0)
        }
        .card(9)
        .accessibilityElement(children: .combine)
    }
}
