import SwiftUI
import UniformTypeIdentifiers

struct MoreView: View {
    var body: some View {
        List {
            NavigationLink { VisitView() } label: {
                Label(tr("Reports and doctor visit", "التقارير وزيارة الطبيب"), systemImage: "doc.text.fill")
            }
            NavigationLink { UpcomingView() } label: {
                Label(tr("Coming up: tests and follow-ups", "القادم: الفحوصات والمتابعات"), systemImage: "calendar")
            }
            NavigationLink { ProfileView() } label: {
                Label(tr("Medical profile", "الملف الطبي"), systemImage: "person.text.rectangle.fill")
            }
            NavigationLink { AboutView() } label: {
                Label(tr("About and data", "عن التطبيق والبيانات"), systemImage: "info.circle.fill")
            }
        }
        .navigationTitle(tr("More", "المزيد"))
    }
}

struct VisitView: View {
    @EnvironmentObject private var data: HealthData

    var body: some View {
        let summary = ruleSummary(data)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(tr("Built from your own records. Share it or show it on your phone.",
                        "من سجلّك أنت. شاركه أو اعرضه من جوالك.")).foregroundStyle(.secondary)
                Text(summary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
                    .textSelection(.enabled)
                ShareLink(item: summary) { Label(tr("Share", "مشاركة"), systemImage: "square.and.arrow.up") }
                    .buttonStyle(.bordered)
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(tr("For your next doctor visit", "لزيارتك القادمة للطبيب"))
    }
}

struct UpcomingView: View {
    @EnvironmentObject private var data: HealthData
    @State private var adding = false

    var body: some View {
        let items = data.upcoming.sorted { ($0.done ? 1 : 0, $0.due) < ($1.done ? 1 : 0, $1.due) }
        List {
            ForEach(items) { u in
                HStack {
                    Button {
                        var c = u; c.done.toggle(); data.update(c)
                    } label: {
                        Image(systemName: u.done ? "checkmark.circle.fill" : "circle").foregroundStyle(brandGreen)
                    }
                    .buttonStyle(.plain)
                    VStack(alignment: .leading) {
                        Text(u.title).font(.headline)
                        Text(u.due + (u.note.isEmpty ? "" : " · \(u.note)")).font(.caption)
                            .foregroundStyle(!u.done && u.due < Day.today ? brandRed : .secondary)
                    }
                }
                .swipeActions { Button(tr("Delete", "حذف"), role: .destructive) { data.remove(u) } }
            }
        }
        .overlay {
            if items.isEmpty { ContentUnavailableView(tr("No follow-up planned.", "لا متابعة مخطّطة."), systemImage: "calendar") }
        }
        .navigationTitle(tr("Coming up", "القادم"))
        .toolbar {
            Button { adding = true } label: { Label(tr("Plan a test or visit", "خطّط فحصًا أو زيارة"), systemImage: "plus") }
        }
        .sheet(isPresented: $adding) { AddUpcomingView() }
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
        .navigationTitle(tr("Medical profile", "الملف الطبي"))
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
                Text("Copyright (c) 2026 IbnKabed").font(.caption).foregroundStyle(.secondary)
                    .environment(\.layoutDirection, .leftToRight)
            }
        }
        .navigationTitle(tr("About and data", "عن التطبيق والبيانات"))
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
        .confirmationDialog(tr("Delete all results and medications from this phone?", "حذف كل النتائج والأدوية من هذا الجوال؟"),
                            isPresented: $confirm, titleVisibility: .visible) {
            Button(tr("Delete", "حذف"), role: .destructive) { data.clear() }
        }
    }
}
