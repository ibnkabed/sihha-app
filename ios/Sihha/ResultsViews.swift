import SwiftUI

struct ResultsView: View {
    @EnvironmentObject private var data: HealthData
    @State private var adding = false

    var body: some View {
        let series = data.series()
        Group {
            if series.isEmpty {
                ContentUnavailableView {
                    Label(tr("No results yet", "لا تحاليل بعد"), systemImage: "testtube.2")
                } description: {
                    Text(tr("Add the values from your last lab report.", "أضف قيم آخر تقرير تحاليل."))
                } actions: {
                    Button(tr("Add result", "إضافة نتيجة")) { adding = true }.buttonStyle(.borderedProminent)
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(series) { s in
                            NavigationLink { TestView(name: s.name) } label: { SeriesCard(series: s) }.buttonStyle(.plain)
                        }
                    }
                    .padding()
                }
                .background(Color(.systemGroupedBackground))
            }
        }
        .navigationTitle(tr("Results", "التحاليل"))
        .toolbar {
            Button { adding = true } label: { Label(tr("Add result", "إضافة نتيجة"), systemImage: "plus") }
        }
        .sheet(isPresented: $adding) { AddResultView(presetName: "") }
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
                        HStack(alignment: .lastTextBaseline) {
                            Text(fmt(s.latest.value)).font(.system(size: 40, weight: .bold)).foregroundStyle(levelColor(s.latest.level))
                            Text(s.latest.unit)
                            Spacer()
                            LevelChip(level: s.latest.level)
                        }
                        Text("\(tr("Range", "المدى")) \(rangeText(s.latest))").foregroundStyle(.secondary)
                        HistoryChart(series: s).frame(height: 180).padding(.vertical, 8)
                    }
                    Section(tr("History", "السجل")) {
                        ForEach(s.results.reversed()) { r in
                            VStack(alignment: .leading) {
                                Text("\(fmt(r.value)) \(r.unit)").font(.body.weight(.medium)).foregroundStyle(levelColor(r.level))
                                Text(r.date + (r.note.isEmpty ? "" : " · \(r.note)")).font(.caption).foregroundStyle(.secondary)
                            }
                            .swipeActions {
                                Button(tr("Delete", "حذف"), role: .destructive) { data.remove(r) }
                            }
                        }
                    }
                }
                .navigationTitle(s.name)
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
        Group {
            if data.meds.isEmpty {
                ContentUnavailableView {
                    Label(tr("No medications or supplements yet.", "لا أدوية ولا مكملات بعد."), systemImage: "pills")
                } actions: {
                    Button(tr("Add medication or supplement", "إضافة دواء أو مكمل")) { adding = true }.buttonStyle(.borderedProminent)
                }
            } else {
                List {
                    ForEach(data.meds.sorted { $0.active && !$1.active }) { m in
                        HStack {
                            Image(systemName: m.supplement ? "leaf.fill" : "pills.fill").foregroundStyle(brandGreen)
                            VStack(alignment: .leading) {
                                Text("\(m.name) \(m.dose)".trimmingCharacters(in: .whitespaces)).font(.headline)
                                Text(m.schedule).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Toggle(tr("Taking now", "أتناوله الآن"), isOn: Binding(
                                get: { m.active },
                                set: { var c = m; c.active = $0; data.update(c) }
                            ))
                            .labelsHidden()
                        }
                        .swipeActions {
                            Button(tr("Delete", "حذف"), role: .destructive) { data.remove(m) }
                        }
                    }
                }
            }
        }
        .navigationTitle(tr("Meds", "الأدوية"))
        .toolbar {
            Button { adding = true } label: { Label(tr("Add medication or supplement", "إضافة دواء أو مكمل"), systemImage: "plus") }
        }
        .sheet(isPresented: $adding) { AddMedView() }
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
