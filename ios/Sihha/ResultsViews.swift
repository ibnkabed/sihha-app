import SwiftUI

struct ResultsView: View {
    enum Part: Hashable { case outside, all, next }

    @EnvironmentObject private var data: HealthData
    @EnvironmentObject private var way: Way
    @State private var part: Part = .outside
    @State private var adding = false
    @State private var planning = false
    @State private var search = ""

    var body: some View {
        let series = data.series()
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Segments(items: [(.outside, tr("Outside", "خارج المدى")), (.all, tr("All", "الكل")), (.next, tr("Coming up", "القادم"))], chosen: $part)
                if part == .next { UpcomingList(planning: $planning) } else if series.isEmpty {
                    EmptyCard(symbol: "testtube.2", title: tr("No results yet", "لا تحاليل بعد"),
                              text: tr("Add the values from your last lab report, with your lab's own range.", "أضف قيم آخر تقرير، بمدى مختبرك نفسه."),
                              button: tr("Add result", "إضافة نتيجة")) { adding = true }
                } else if part == .outside { outside(series) } else { all(series) }
            }
            .padding(.horizontal, 16).padding(.bottom, 20)
        }
        .background(Look.page)
        .navigationTitle(tr("Results", "التحاليل"))
        .toolbar {
            Button { if part == .next { planning = true } else { adding = true } } label: {
                Label(part == .next ? tr("Plan a test or visit", "خطّط فحصًا أو زيارة") : tr("Add result", "إضافة نتيجة"), systemImage: "plus")
            }
        }
        .sheet(isPresented: $adding) { AddResultView(presetName: "") }
        .onAppear(perform: follow)
        .onChange(of: way.results) { follow() }
    }

    /// Another page asked for one of the three parts.
    private func follow() {
        guard let wanted = way.results else { return }
        part = wanted
        way.results = nil
    }

    @ViewBuilder private func outside(_ series: [TestSeries]) -> some View {
        let list = series.filter { $0.latest.level == .low || $0.latest.level == .high }
        if list.isEmpty {
            EmptyCard(symbol: "checkmark", title: tr("All in range", "كلها ضمن المدى"), text: tr("The latest value of every test is inside your lab's range.", "آخر قيمة لكل تحليل ضمن مدى مختبرك."))
        } else {
            Text(tr("\(list.count) of \(series.count) tests, by their latest value", "\(list.count) من \(series.count) حسب آخر قيمة لكل تحليل")).font(.footnote).foregroundStyle(Look.dim)
            ForEach(list) { s in NavigationLink { TestView(name: s.name) } label: { SeriesCard(series: s) }.buttonStyle(.plain) }
        }
    }

    @ViewBuilder private func all(_ series: [TestSeries]) -> some View {
        let wanted = search.trimmingCharacters(in: .whitespaces)
        let list = series.filter { wanted.isEmpty || $0.name.localizedCaseInsensitiveContains(wanted) }.sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
        if series.count > 6 {
            TextField(tr("Search by test name", "ابحث باسم التحليل"), text: $search).padding(13).autocorrectionDisabled()
                .background(Look.card, in: RoundedRectangle(cornerRadius: 14)).overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Look.line))
        }
        if list.isEmpty { Text(tr("No test with this name", "لا تحليل بهذا الاسم")).foregroundStyle(Look.dim).frame(maxWidth: .infinity).padding(24) } else {
            Rows {
                ForEach(list) { s in
                    NavigationLink { TestView(name: s.name) } label: { line(s, s.id == list[0].id) }.buttonStyle(.plain)
                }
            }
        }
    }

    private func line(_ s: TestSeries, _ first: Bool) -> some View {
        let r = s.latest
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(s.name).font(.body.weight(.semibold)).multilineTextAlignment(.leading)
                Text(Day.shown(r.date)).font(.footnote).foregroundStyle(Look.dim)
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 2) {
                Text(fmt(r.value)).font(.body.bold()).monospacedDigit()
                Text(r.unit).font(.caption).foregroundStyle(Look.dim)
            }
            Image(systemName: r.level == .high ? "arrow.up" : r.level == .low ? "arrow.down" : r.level == .normal ? "checkmark" : "minus")
                .font(.footnote.bold()).foregroundStyle(levelColor(r.level)).frame(width: 30, height: 30)
                .background(levelColor(r.level).opacity(0.14), in: RoundedRectangle(cornerRadius: 9))
                .accessibilityLabel(levelText(r.level))
        }
        .padding(.horizontal, 13).padding(.vertical, 10)
        .overlay(alignment: .top) { if !first { Rectangle().fill(Look.line).frame(height: 1) } }
        .contentShape(Rectangle())
    }
}

/// Planned tests and visits, inside the Results page.
struct UpcomingList: View {
    @EnvironmentObject private var data: HealthData
    @Binding var planning: Bool

    var body: some View {
        let items = data.upcoming.sorted { ($0.done ? 1 : 0, $0.due) < ($1.done ? 1 : 0, $1.due) }
        VStack(spacing: 10) {
            if items.isEmpty {
                EmptyCard(symbol: "calendar", title: tr("Nothing planned", "لا شيء مخطط"), text: tr("Note the next test or doctor visit and its date.", "سجّل الفحص القادم أو زيارة الطبيب وموعدها."),
                          button: tr("Plan a test or visit", "خطّط فحصًا أو زيارة")) { planning = true }
            }
            ForEach(items) { u in
                HStack(spacing: 12) {
                    Button { var c = u; c.done.toggle(); data.update(c) } label: {
                        Image(systemName: u.done ? "checkmark.circle.fill" : "circle").font(.title2).foregroundStyle(Look.accent).frame(width: 40, height: 44)
                    }
                    .buttonStyle(.plain).accessibilityLabel(tr("Done", "تم"))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(u.title).font(.body.weight(.semibold)).strikethrough(u.done)
                        Text(Day.shown(u.due) + (u.note.isEmpty ? "" : " · \(u.note)")).font(.footnote).foregroundStyle(Look.dim)
                    }
                    Spacer(minLength: 6)
                    if !u.done { Pill(text: daysAway(u.due), color: u.due < Day.today ? Look.bad : Look.accent) }
                    Menu { Button(tr("Delete", "حذف"), role: .destructive) { data.remove(u) } } label: { Image(systemName: "ellipsis").frame(width: 34, height: 44).foregroundStyle(Look.dim) }
                        .accessibilityLabel(tr("More", "المزيد"))
                }
                .card(10).opacity(u.done ? 0.6 : 1)
            }
        }
        .sheet(isPresented: $planning) { AddUpcomingView() }
    }
}

struct TestView: View {
    @EnvironmentObject private var data: HealthData
    let name: String
    @State private var adding = false

    var body: some View {
        Group {
            if let s = data.series(named: name) {
                List {
                    Section {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(fmt(s.latest.value)).font(.system(size: 42, weight: .bold)).monospacedDigit()
                                Text(s.latest.unit).foregroundStyle(Look.dim)
                                Spacer()
                                LevelPill(level: s.latest.level)
                            }
                            RangeBar(result: s.latest)
                            Text(tr("Your lab's range ", "مدى مختبرك ") + rangeText(s.latest)).font(.footnote).foregroundStyle(Look.dim)
                            if let c = s.change {
                                Text(tr("\(signed(c))% since the last time", "\(signed(c))% عن المرة السابقة")).font(.footnote.weight(.semibold))
                            }
                            if s.results.count > 1 { HistoryChart(series: s).frame(height: 190).padding(.top, 6) }
                        }
                        .padding(.vertical, 6)
                    }
                    .listRowBackground(Look.card)
                    Section(tr("History", "السجل")) {
                        ForEach(s.results.reversed()) { r in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(fmt(r.value)) \(r.unit)").font(.body.weight(.semibold))
                                    Text(Day.shown(r.date) + (r.note.isEmpty ? "" : " · \(r.note)")).font(.footnote).foregroundStyle(Look.dim)
                                }
                                Spacer()
                                LevelPill(level: r.level)
                            }
                            .swipeActions { Button(tr("Delete", "حذف"), role: .destructive) { data.remove(r) } }
                        }
                    }
                    .listRowBackground(Look.card)
                }
                .flat()
                .navigationTitle(s.name).navigationBarTitleDisplayMode(.inline)
            } else {
                ContentUnavailableView(tr("No results yet", "لا تحاليل بعد"), systemImage: "testtube.2")
            }
        }
        .toolbar {
            Button { adding = true } label: { Label(tr("Add result", "إضافة نتيجة"), systemImage: "plus") }
        }
        .sheet(isPresented: $adding) { AddResultView(presetName: name) }
    }
}

struct AddResultView: View {
    @EnvironmentObject private var data: HealthData
    @Environment(\.dismiss) private var dismiss
    let presetName: String

    @State private var name = ""
    @State private var value = ""
    @State private var unit = ""
    @State private var low = ""
    @State private var high = ""
    @State private var date = Date()
    @State private var note = ""
    @State private var prepared = false

    private var suggestions: [CatalogTest] {
        guard presetName.isEmpty, name.count >= 2 else { return [] }
        let own = data.series().map { CatalogTest(name: $0.name, unit: $0.latest.unit, low: $0.latest.low, high: $0.latest.high) }
        var seen = Set<String>()
        return (own + catalog).filter { c in
            let key = c.name.lowercased()
            guard !seen.contains(key) else { return false }
            seen.insert(key)
            return c.name.localizedCaseInsensitiveContains(name) && c.name.caseInsensitiveCompare(name) != .orderedSame
        }
        .prefix(4).map { $0 }
    }

    private var valid: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty && parseNumber(value) != nil }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(tr("Test", "التحليل"), text: $name).disabled(!presetName.isEmpty)
                    ForEach(suggestions, id: \.self) { c in
                        Button("\(c.name) (\(c.unit))") {
                            name = c.name; unit = c.unit
                            low = c.low.map(fmt) ?? ""; high = c.high.map(fmt) ?? ""
                        }
                    }
                }
                Section {
                    TextField(tr("Value", "القيمة"), text: $value).keyboardType(.decimalPad)
                    TextField(tr("Unit", "الوحدة"), text: $unit)
                    TextField(tr("Low limit", "الحد الأدنى"), text: $low).keyboardType(.decimalPad)
                    TextField(tr("High limit", "الحد الأعلى"), text: $high).keyboardType(.decimalPad)
                }
                Section {
                    DatePicker(tr("Date", "التاريخ"), selection: $date, displayedComponents: .date)
                    TextField(tr("Note", "ملاحظة"), text: $note)
                }
            }
            .flat()
            .navigationTitle(tr("Add result", "إضافة نتيجة"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(tr("Cancel", "إلغاء")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Save", "حفظ")) {
                        guard let v = parseNumber(value) else { return }
                        data.add(LabResult(test: name.trimmingCharacters(in: .whitespaces), value: v,
                                           unit: unit.trimmingCharacters(in: .whitespaces),
                                           low: parseNumber(low), high: parseNumber(high),
                                           date: Day.string(date), note: note.trimmingCharacters(in: .whitespaces)))
                        dismiss()
                    }
                    .disabled(!valid)
                }
            }
            .onAppear {
                guard !prepared else { return }
                prepared = true
                name = presetName
                if let last = data.series(named: presetName)?.latest {
                    unit = last.unit
                    low = last.low.map(fmt) ?? ""
                    high = last.high.map(fmt) ?? ""
                }
            }
        }
    }
}

struct MedsView: View {
    @EnvironmentObject private var data: HealthData
    @State private var adding = false

    var body: some View {
        let taking = data.meds.filter(\.active), stopped = data.meds.filter { !$0.active }
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if data.meds.isEmpty {
                    EmptyCard(symbol: "pills.fill", title: tr("Nothing here yet", "لا شيء هنا بعد"), text: tr("Keep your medications and supplements with their doses, and show them to your doctor.", "احفظ أدويتك ومكملاتك بجرعاتها، واعرضها على طبيبك."),
                              button: tr("Add medication or supplement", "إضافة دواء أو مكمل")) { adding = true }
                }
                group(tr("Taking now", "أتناوله الآن"), taking)
                group(tr("Stopped", "متوقف"), stopped)
            }
            .padding(.horizontal, 16).padding(.bottom, 20)
        }
        .background(Look.page)
        .navigationTitle(tr("Meds", "الأدوية"))
        .toolbar {
            Button { adding = true } label: { Label(tr("Add medication or supplement", "إضافة دواء أو مكمل"), systemImage: "plus") }
        }
        .sheet(isPresented: $adding) { AddMedView() }
    }

    @ViewBuilder private func group(_ title: String, _ list: [Med]) -> some View {
        if !list.isEmpty {
            Text(title).font(.headline).padding(.top, 8)
            ForEach(list) { m in
                HStack(spacing: 12) {
                    RoundIcon(symbol: m.supplement ? "leaf.fill" : "pills.fill", color: m.active ? Look.accent : Look.dim)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(m.name) \(m.dose)".trimmingCharacters(in: .whitespaces)).font(.body.weight(.semibold))
                        Text([m.supplement ? tr("Supplement", "مكمل") : tr("Medication", "دواء"), m.schedule].filter { !$0.isEmpty }.joined(separator: " · ")).font(.footnote).foregroundStyle(Look.dim)
                    }
                    Spacer(minLength: 6)
                    Toggle(tr("Taking now", "أتناوله الآن"), isOn: Binding(get: { m.active }, set: { var c = m; c.active = $0; data.update(c) })).labelsHidden()
                    Menu { Button(tr("Delete", "حذف"), role: .destructive) { data.remove(m) } } label: { Image(systemName: "ellipsis").frame(width: 34, height: 44).foregroundStyle(Look.dim) }
                        .accessibilityLabel(tr("More", "المزيد"))
                }
                .card(11)
            }
        }
    }
}

struct AddMedView: View {
    @EnvironmentObject private var data: HealthData
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var dose = ""
    @State private var schedule = ""
    @State private var supplement = true

    var body: some View {
        NavigationStack {
            Form {
                Picker("", selection: $supplement) {
                    Text(tr("Supplement", "مكمل")).tag(true)
                    Text(tr("Medication", "دواء")).tag(false)
                }
                .pickerStyle(.segmented)
                TextField(tr("Name", "الاسم"), text: $name)
                TextField(tr("Dose", "الجرعة"), text: $dose)
                TextField(tr("When (e.g. daily after lunch)", "الموعد (مثل: يوميًا بعد الغداء)"), text: $schedule)
            }
            .flat()
            .navigationTitle(tr("Add medication or supplement", "إضافة دواء أو مكمل"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(tr("Cancel", "إلغاء")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Save", "حفظ")) {
                        data.add(Med(name: name.trimmingCharacters(in: .whitespaces), dose: dose.trimmingCharacters(in: .whitespaces),
                                     schedule: schedule.trimmingCharacters(in: .whitespaces), supplement: supplement))
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
