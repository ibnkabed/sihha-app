import SwiftUI
import UniformTypeIdentifiers

struct MoreView: View {
    @EnvironmentObject private var way: Way

    var body: some View {
        ScrollView {
            Rows {
                NavigationLink { VisitView() } label: { RowLine(symbol: "doc.text.fill", title: tr("Summary for your doctor", "ملخص لطبيبك"), text: tr("Out of range, changes, meds and profile", "ما خرج عن المدى وما تغيّر والأدوية والملف"), first: true) }
                NavigationLink { ProfileView() } label: { RowLine(symbol: "person.text.rectangle.fill", title: tr("Medical profile", "الملف الطبي"), text: tr("Blood type, conditions, allergies, doctors", "فصيلة الدم والحالات والحساسية والأطباء")) }
                NavigationLink { GoalsView() } label: { RowLine(symbol: "target", title: tr("My goals", "أهدافي"), text: tr("Steps, sleep and exercise a day", "الخطوات والنوم والتمارين في اليوم")) }
                Button { UIApplication.shared.open(Support.url) } label: { RowLine(symbol: "text.bubble.fill", title: tr("Support", "الدعم الفني"), text: tr("Report a problem or ask a question", "بلّغ عن مشكلة أو اسأل سؤالًا")) }
                NavigationLink { AboutView() } label: { RowLine(symbol: "info.circle.fill", title: tr("About and data", "عن التطبيق والبيانات"), text: tr("Export, import, delete", "التصدير والاستيراد والحذف")) }
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 16)
        }
        .background(Look.page)
        .navigationTitle(tr("More", "المزيد"))
        .navigationDestination(isPresented: $way.visit) { VisitView() }
    }
}

/// The daily goals behind the rings.
struct GoalsView: View {
    @EnvironmentObject private var data: HealthData

    var body: some View {
        Form {
            Section {
                line(.steps, \.steps, 1000...30_000, 500)
                line(.sleep, \.sleep, 4...12, 0.5)
                line(.exercise, \.exercise, 5...180, 5)
            } footer: {
                Text(tr("A ring closes when the day reaches its goal. The other measures are compared with your own usual, not with a medical limit.",
                        "تكتمل الحلقة حين يبلغ اليوم هدفه. وتُقارن بقية المقاييس بمعتادك أنت، لا بحد طبي."))
            }
            .listRowBackground(Look.card)
        }
        .flat()
        .navigationTitle(tr("My goals", "أهدافي")).navigationBarTitleDisplayMode(.inline)
    }

    private func line(_ m: Metric, _ key: WritableKeyPath<Goals, Double>, _ range: ClosedRange<Double>, _ step: Double) -> some View {
        Stepper(value: Binding(get: { data.goals[keyPath: key] }, set: { var g = data.goals; g[keyPath: key] = $0; data.setGoals(g) }), in: range, step: step) {
            VStack(alignment: .leading, spacing: 2) {
                Text(m.label).font(.body.weight(.semibold))
                Text("\(m.format(data.goals[keyPath: key])) \(m.unitText)").foregroundStyle(Look.dim).monospacedDigit()
            }
        }
        .accessibilityIdentifier("goal-\(m.rawValue)")
    }
}

/// The summary for a doctor, large enough to read from the phone.
struct VisitView: View {
    @EnvironmentObject private var data: HealthData

    var body: some View {
        let parts = summaryParts(data)
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text(tr("From your own records, by plain rules. Show it or share it.", "من سجلّك أنت، بقواعد واضحة. اعرضه أو شاركه.")).font(.subheadline).foregroundStyle(Look.dim)
                ForEach(parts, id: \.title) { p in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(p.title).font(.headline).foregroundStyle(Look.accent)
                        ForEach(p.lines, id: \.self) { Text($0).frame(maxWidth: .infinity, alignment: .leading) }
                    }
                    .textSelection(.enabled)
                    .card()
                }
                ShareLink(item: ruleSummary(data)) { Label(tr("Share", "مشاركة"), systemImage: "square.and.arrow.up") }.buttonStyle(MainButton())
            }
            .padding(.horizontal, 16).padding(.bottom, 20)
        }
        .background(Look.page)
        .navigationTitle(tr("Summary for your doctor", "ملخص لطبيبك")).navigationBarTitleDisplayMode(.inline)
    }
}

struct AddUpcomingView: View {
    @EnvironmentObject private var data: HealthData
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var due = Calendar.current.date(byAdding: .month, value: 3, to: Date()) ?? Date()
    @State private var note = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField(tr("What (e.g. Vitamin D re-test)", "ماذا (مثل: إعادة فيتامين د)"), text: $title)
                DatePicker(tr("When", "متى"), selection: $due, displayedComponents: .date)
                TextField(tr("Note", "ملاحظة"), text: $note)
            }
            .flat()
            .navigationTitle(tr("Plan", "خطّط"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(tr("Cancel", "إلغاء")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Save", "حفظ")) {
                        data.add(Upcoming(title: title.trimmingCharacters(in: .whitespaces), due: Day.string(due),
                                          note: note.trimmingCharacters(in: .whitespaces)))
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

struct ProfileView: View {
    @EnvironmentObject private var data: HealthData
    @State private var p = MedicalProfile()
    @State private var loaded = false
    @State private var saved = false

    var body: some View {
        Form {
            Group {
            Section {
                TextField(tr("Blood type", "فصيلة الدم"), text: $p.bloodType)
            } footer: {
                Text(tr("Kept on this phone; added to the doctor summary.", "يبقى على هذا الجوال، ويُضاف إلى ملخص الطبيب."))
            }
            Section(tr("Conditions", "الحالات المرضية")) { TextField("", text: $p.conditions, axis: .vertical).lineLimit(2...6) }
            Section(tr("Allergies", "الحساسية")) { TextField("", text: $p.allergies, axis: .vertical).lineLimit(2...6) }
            Section(tr("Doctors and clinics", "الأطباء والعيادات")) { TextField("", text: $p.doctors, axis: .vertical).lineLimit(2...6) }
            Section(tr("Notes", "ملاحظات")) { TextField("", text: $p.notes, axis: .vertical).lineLimit(3...8) }
            Button(saved ? tr("Saved", "حُفظ") : tr("Save", "حفظ")) { data.setProfile(p); saved = true }
            }
            .listRowBackground(Look.card)
        }
        .flat()
        .navigationTitle(tr("Medical profile", "الملف الطبي")).navigationBarTitleDisplayMode(.inline)
        .onAppear { if !loaded { p = data.profile; loaded = true } }
        .onChange(of: p) { saved = false }
    }
}

/// The export file, shared through the system sheet.
struct ExportFile: Transferable {
    let data: Data
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .json) { $0.data }
            .suggestedFileName("health-\(Day.today).json")
    }
}

struct AboutView: View {
    @EnvironmentObject private var data: HealthData
    @State private var importing = false
    @State private var confirm = false
    @State private var status: String?

    var body: some View {
        List {
            Section {
                Text(tr("""
                Sihha keeps your lab results, medications and supplements on your phone, flags values outside your lab's range, and prepares a summary for your doctor.

                It does not diagnose or recommend treatment. Medical decisions stay with your doctor.

                Your data stays on this phone. Nothing is uploaded, and there is no AI model in this app.
                """, """
                صحة يحفظ نتائج تحاليلك وأدويتك ومكملاتك على جوالك، وينبّهك إلى القيم الخارجة عن مدى مختبرك، ويجهّز ملخصًا لطبيبك.

                لا يشخّص ولا يصف علاجًا، والقرار الطبي لطبيبك.

                بياناتك تبقى على هذا الجوال، ولا يُرفع منها شيء، ولا نموذج ذكاء اصطناعي في هذا التطبيق.
                """))
            }
            Section {
                ShareLink(item: ExportFile(data: data.exportJSON()), preview: SharePreview("health-\(Day.today).json")) {
                    Label(tr("Export data", "تصدير البيانات"), systemImage: "square.and.arrow.up")
                }
                Button { importing = true } label: { Label(tr("Import data", "استيراد البيانات"), systemImage: "square.and.arrow.down") }
                Button(tr("Delete all data", "حذف كل البيانات"), role: .destructive) { confirm = true }
                if let status { Text(status).font(.footnote) }
            }
            Section {
                Link(tr("Source code on GitHub", "الكود المصدري على GitHub"), destination: URL(string: "https://github.com/ibnkabed/sihha-app")!)
                Text("Sihha \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "") · Copyright (c) 2026 IbnKabed").font(.caption).foregroundStyle(Look.dim)
                    .environment(\.layoutDirection, .leftToRight)
            }
        }
        .flat()
        .navigationTitle(tr("About and data", "عن التطبيق والبيانات")).navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            do {
                let url = try result.get()
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                try data.importJSON(Data(contentsOf: url))
                status = tr("Imported", "استُوردت البيانات")
            } catch {
                status = error.localizedDescription
            }
        }
        .confirmationDialog(tr("Delete everything Sihha keeps on this phone?", "حذف كل بياناتك من هذا الجوال؟"),
                            isPresented: $confirm, titleVisibility: .visible) {
            Button(tr("Delete", "حذف"), role: .destructive) { data.clear() }
        }
    }
}
