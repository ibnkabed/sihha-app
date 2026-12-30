package com.ibnkabed.health

import android.content.Intent
import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneOffset

// ---- Results

@Composable
fun ResultsPage(store: Store, wellness: Wellness, way: Way) {
    var planning by remember { mutableStateOf(false) }
    var search by remember { mutableStateOf("") }
    val series = store.series()
    PageOf(tr("Results", "التحاليل"), action = {
        if (way.part == Part.NEXT) AddButton(tr("Plan a test or visit", "خطّط فحصًا أو زيارة")) { planning = true } else AddButton(tr("Add result", "إضافة نتيجة")) { way.adding = "" }
    }) {
        Segments(listOf(Part.OUTSIDE to tr("Outside", "خارج المدى"), Part.ALL to tr("All", "الكل"), Part.NEXT to tr("Coming up", "القادم")), way.part) { way.part = it }
        when {
            way.part == Part.NEXT -> Upcoming(wellness) { planning = true }
            series.isEmpty() -> EmptyCard(Icons.Filled.Science, tr("No results yet", "لا تحاليل بعد"), tr("Add the values from your last lab report, with your lab's own range.", "أضف قيم آخر تقرير، بمدى مختبرك نفسه."), tr("Add result", "إضافة نتيجة")) { way.adding = "" }
            way.part == Part.OUTSIDE -> {
                val list = series.filter { it.outside }
                if (list.isEmpty()) EmptyCard(Icons.Filled.Check, tr("All in range", "كلها ضمن المدى"), tr("The latest value of every test is inside your lab's range.", "آخر قيمة لكل تحليل ضمن مدى مختبرك."))
                else { Small(tr("${list.size} of ${series.size} tests, by their latest value", "${list.size} من ${series.size} حسب آخر قيمة لكل تحليل")); list.forEach { s -> SeriesCard(s) { way.test = s.name } } }
            }
            else -> {
                val list = series.filter { it.name.contains(search.trim(), true) }.sortedBy { it.name.lowercase() }
                if (series.size > 6) Field(search, tr("Search by test name", "ابحث باسم التحليل")) { search = it }
                if (list.isEmpty()) Small(tr("No test with this name", "لا تحليل بهذا الاسم"), Modifier.padding(24.dp))
                else Rows { list.forEachIndexed { i, s -> if (i > 0) HorizontalDivider(color = look.line); TestLine(s) { way.test = s.name } } }
            }
        }
    }
    if (planning) PlanDialog(wellness) { planning = false }
}

@Composable
private fun TestLine(s: TestSeries, click: () -> Unit) = Row(Modifier.fillMaxWidth().clickable(role = Role.Button, onClick = click).padding(horizontal = 13.dp, vertical = 10.dp), Arrangement.spacedBy(10.dp), Alignment.CenterVertically) {
    val r = s.latest; val l = r.level()
    Column(Modifier.weight(1f)) { Text(s.name, fontWeight = FontWeight.SemiBold); Small(shown(r.date)) }
    Column(horizontalAlignment = Alignment.End) { Text(fmt(r.value), fontWeight = FontWeight.Bold); Text(r.unit, color = look.dim, fontSize = 12.sp) }
    Box(Modifier.size(30.dp).background(levelColor(l).copy(alpha = 0.14f), RoundedCornerShape(9.dp)), Alignment.Center) {
        Icon(when (l) { Level.HIGH -> Icons.Filled.ArrowUpward; Level.LOW -> Icons.Filled.ArrowDownward; Level.NORMAL -> Icons.Filled.Check; Level.UNKNOWN -> Icons.Filled.Remove }, levelText(l), Modifier.size(17.dp), tint = levelColor(l))
    }
}

@Composable
fun SeriesCard(s: TestSeries, click: () -> Unit) = Panel(click = click) {
    val r = s.latest
    Row(verticalAlignment = Alignment.CenterVertically) { Text(s.name, Modifier.weight(1f), fontWeight = FontWeight.Bold); LevelPill(r.level()) }
    Row {
        Text(fmt(r.value), Modifier.alignByBaseline(), fontSize = 24.sp, fontWeight = FontWeight.Bold); Spacer(Modifier.width(5.dp)); Small(r.unit, Modifier.alignByBaseline().weight(1f)); Small(tr("Range ", "المدى ") + rangeText(r), Modifier.alignByBaseline())
    }
    RangeBar(r)
    Small(shown(r.date) + (s.previous?.let { tr(" · before: ", " · السابق: ") + fmt(it.value) } ?: ""), Modifier.padding(top = 3.dp))
}

@Composable
fun TestPage(s: TestSeries, store: Store, way: Way) = PageOf(s.name, { way.test = null }, { AddButton(tr("Add result", "إضافة نتيجة")) { way.adding = s.name } }) {
    val r = s.latest
    Panel {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(fmt(r.value), fontSize = 42.sp, fontWeight = FontWeight.Bold); Spacer(Modifier.width(6.dp)); Text(r.unit, Modifier.weight(1f), color = look.dim); LevelPill(r.level())
        }
        RangeBar(r)
        Small(tr("Your lab's range ", "مدى مختبرك ") + rangeText(r), Modifier.padding(top = 4.dp))
        s.change?.let { Small(tr("${signed(it)}% since the last time", "${signed(it)}% عن المرة السابقة"), color = look.ink) }
        if (s.results.size > 1) HistoryChart(s)
    }
    Heading(tr("History", "السجل"))
    Rows {
        s.results.reversed().forEachIndexed { i, x ->
            if (i > 0) HorizontalDivider(color = look.line)
            Row(Modifier.padding(start = 13.dp, top = 6.dp, bottom = 6.dp), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) { Text("${fmt(x.value)} ${x.unit}", fontWeight = FontWeight.SemiBold); Small(shown(x.date) + if (x.note.isBlank()) "" else " · ${x.note}") }
                LevelPill(x.level()); DeleteMenu { store.remove(x) }
            }
        }
    }
}

@Composable
private fun Upcoming(wellness: Wellness, plan: () -> Unit) {
    if (wellness.upcoming.isEmpty()) EmptyCard(Icons.Filled.Event, tr("Nothing planned", "لا شيء مخطط"), tr("Note the next test or doctor visit and its date.", "سجّل الفحص القادم أو زيارة الطبيب وموعدها."), tr("Plan a test or visit", "خطّط فحصًا أو زيارة"), plan)
    wellness.upcoming.sortedWith(compareBy({ it.done }, { it.due })).forEach { u ->
        Panel(Modifier.faded(u.done), 6.dp) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Checkbox(u.done, { wellness.updateUpcoming(u.copy(done = it)) })
                Column(Modifier.weight(1f)) { Text(u.title, fontWeight = FontWeight.SemiBold, textDecoration = if (u.done) TextDecoration.LineThrough else null); Small(shown(u.due) + if (u.note.isBlank()) "" else " · ${u.note}") }
                if (!u.done) Pill(daysAway(u.due), if (u.due < LocalDate.now()) look.bad else look.accent)
                DeleteMenu { wellness.removeUpcoming(u) }
            }
        }
    }
}

// ---- Meds

@Composable
fun MedsPage(store: Store) {
    var adding by remember { mutableStateOf(false) }
    val name = tr("Add medication or supplement", "إضافة دواء أو مكمل")
    PageOf(tr("Meds", "الأدوية"), action = { AddButton(name) { adding = true } }) {
        if (store.meds.isEmpty()) EmptyCard(Icons.Filled.Medication, tr("Nothing here yet", "لا شيء هنا بعد"), tr("Keep your medications and supplements with their doses, and show them to your doctor.", "احفظ أدويتك ومكملاتك بجرعاتها، واعرضها على طبيبك."), name) { adding = true }
        listOf(true to tr("Taking now", "أتناوله الآن"), false to tr("Stopped", "متوقف")).forEach { (active, title) ->
            val list = store.meds.filter { it.active == active }
            if (list.isNotEmpty()) Heading(title)
            list.forEach { m ->
                Panel(padding = 11.dp) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        RoundIcon(if (m.supplement) Icons.Filled.Spa else Icons.Filled.Medication, if (m.active) look.accent else look.dim); Spacer(Modifier.width(12.dp))
                        Column(Modifier.weight(1f)) { Text("${m.name} ${m.dose}".trim(), fontWeight = FontWeight.SemiBold); Small(listOf(if (m.supplement) tr("Supplement", "مكمل") else tr("Medication", "دواء"), m.schedule).filter { it.isNotBlank() }.joinToString(" · ")) }
                        Switch(m.active, { store.update(m.copy(active = it)) }, Modifier.testTag("taking")); DeleteMenu { store.remove(m) }
                    }
                }
            }
        }
    }
    if (adding) AddMedDialog(store) { adding = false }
}

// ---- More

@Composable
fun MorePage(way: Way) = PageOf(tr("More", "المزيد")) {
    val context = LocalContext.current
    Rows {
        RowLine(Icons.Filled.Description, tr("Summary for your doctor", "ملخص لطبيبك"), tr("Out of range, changes, meds and profile", "ما خرج عن المدى وما تغيّر والأدوية والملف"), true) { way.page = Page.SUMMARY }
        RowLine(Icons.Filled.Badge, tr("Medical profile", "الملف الطبي"), tr("Blood type, conditions, allergies, doctors", "فصيلة الدم والحالات والحساسية والأطباء")) { way.page = Page.PROFILE }
        RowLine(Icons.Filled.Flag, tr("My goals", "أهدافي"), tr("Steps, sleep and exercise a day", "الخطوات والنوم والتمارين في اليوم")) { way.page = Page.GOALS }
        RowLine(Icons.Filled.Sms, tr("Support", "الدعم الفني"), tr("Report a problem or ask a question", "بلّغ عن مشكلة أو اسأل سؤالًا")) { Support.open(context) }
        RowLine(Icons.Filled.Info, tr("About and data", "عن التطبيق والبيانات"), tr("Export, import, delete", "التصدير والاستيراد والحذف")) { way.page = Page.ABOUT }
    }
}

/** The summary for a doctor, large enough to read from the phone. */
@Composable
fun SummaryPage(store: Store, wellness: Wellness, way: Way) = PageOf(tr("Summary for your doctor", "ملخص لطبيبك"), way::back) {
    val context = LocalContext.current
    Small(tr("From your own records, by plain rules. Show it or share it.", "من سجلّك أنت، بقواعد واضحة. اعرضه أو شاركه."))
    summaryParts(store, wellness.profile.value).forEach { p ->
        Panel { Text(p.title, Modifier.padding(bottom = 6.dp), color = look.accent, fontSize = 17.sp, fontWeight = FontWeight.Bold); SelectionContainer { Column(verticalArrangement = Arrangement.spacedBy(6.dp)) { p.lines.forEach { Text(it) } } } }
    }
    MainButton(tr("Share", "مشاركة"), Modifier.fillMaxWidth()) {
        context.startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, ruleSummary(store, wellness.profile.value)), null))
    }
}

/** The daily goals behind the rings. */
@Composable
fun GoalsPage(wellness: Wellness, way: Way) = PageOf(tr("My goals", "أهدافي"), way::back) {
    val g = wellness.goals.value
    Rows {
        GoalLine(Metric.STEPS, g.steps, 1000.0..30_000.0, 500.0, true) { wellness.setGoals(g.copy(steps = it)) }
        GoalLine(Metric.SLEEP, g.sleep, 4.0..12.0, 0.5) { wellness.setGoals(g.copy(sleep = it)) }
        GoalLine(Metric.EXERCISE, g.exercise, 5.0..180.0, 5.0) { wellness.setGoals(g.copy(exercise = it)) }
    }
    Small(tr("A ring closes when the day reaches its goal. The other measures are compared with your own usual, not with a medical limit.", "تكتمل الحلقة حين يبلغ اليوم هدفه. وتُقارن بقية المقاييس بمعتادك أنت، لا بحد طبي."))
}

@Composable
private fun GoalLine(m: Metric, v: Double, range: ClosedFloatingPointRange<Double>, step: Double, first: Boolean = false, set: (Double) -> Unit) {
    if (!first) HorizontalDivider(color = look.line)
    Row(Modifier.padding(13.dp, 8.dp), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
        RoundIcon(m.icon())
        Column(Modifier.weight(1f).padding(start = 4.dp)) { Text(m.label, fontWeight = FontWeight.SemiBold); Small("${m.format(v)} ${m.unitText}") }
        FilledTonalIconButton({ set((v - step).coerceIn(range)) }, Modifier.testTag("less-${m.name}")) { Icon(Icons.Filled.Remove, tr("Less", "أقل")) }
        FilledTonalIconButton({ set((v + step).coerceIn(range)) }, Modifier.testTag("more-${m.name}")) { Icon(Icons.Filled.Add, tr("More", "أكثر")) }
    }
}

@Composable
fun ProfilePage(wellness: Wellness, way: Way) = PageOf(tr("Medical profile", "الملف الطبي"), way::back) {
    var p by remember { mutableStateOf(wellness.profile.value) }
    var saved by remember { mutableStateOf(false) }
    fun set(x: MedicalProfile) { p = x; saved = false }
    Small(tr("Kept on this phone; blood type, conditions and allergies are added to the summary for your doctor.", "يبقى على هذا الجوال، وتُضاف فصيلة الدم والحالات والحساسية إلى ملخص طبيبك."))
    Field(p.bloodType, tr("Blood type", "فصيلة الدم")) { set(p.copy(bloodType = it)) }
    Field(p.conditions, tr("Conditions", "الحالات المرضية"), 2) { set(p.copy(conditions = it)) }
    Field(p.allergies, tr("Allergies", "الحساسية"), 2) { set(p.copy(allergies = it)) }
    Field(p.doctors, tr("Doctors and clinics", "الأطباء والعيادات"), 2) { set(p.copy(doctors = it)) }
    Field(p.notes, tr("Notes", "ملاحظات"), 3) { set(p.copy(notes = it)) }
    MainButton(if (saved) tr("Saved", "حُفظ") else tr("Save", "حفظ"), Modifier.fillMaxWidth()) { wellness.setProfile(p); saved = true }
}

@Composable
fun AboutPage(store: Store, wellness: Wellness, way: Way) = PageOf(tr("About and data", "عن التطبيق والبيانات"), way::back) {
    val context = LocalContext.current
    var status by remember { mutableStateOf("") }
    var confirm by remember { mutableStateOf(false) }
    val failed = tr("This file could not be read.", "تعذّرت قراءة هذا الملف.")
    val save = rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("application/json")) { uri ->
        uri?.let { u -> runCatching { context.contentResolver.openOutputStream(u)!!.use { it.write(store.exportJson().toByteArray()) } }.onSuccess { status = tr("Exported", "صُدّرت البيانات") }.onFailure { status = tr("The file was not written.", "لم يُكتب الملف.") } }
    }
    val load = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        uri?.let { u -> runCatching { context.contentResolver.openInputStream(u)!!.use { store.importJson(it.readBytes().decodeToString()) } }.onSuccess { status = tr("Imported", "استُوردت البيانات") }.onFailure { status = failed } }
    }
    Panel {
        Text(tr("Sihha keeps your lab results, medications, supplements and watch data on your phone, marks what is outside your lab's range, and prepares a summary for your doctor.\n\nIt does not diagnose or recommend treatment. Medical decisions stay with your doctor.\n\nYour data stays on this phone. Nothing is uploaded, and there is no AI model in this app.",
            "صحة يحفظ نتائج تحاليلك وأدويتك ومكملاتك وبيانات ساعتك على جوالك، ويبيّن ما خرج عن مدى مختبرك، ويجهّز ملخصًا لطبيبك.\n\nلا يشخّص ولا يصف علاجًا، والقرار الطبي لطبيبك.\n\nبياناتك تبقى على هذا الجوال، ولا يُرفع منها شيء، ولا نموذج ذكاء اصطناعي في هذا التطبيق."), lineHeight = 24.sp)
    }
    Rows {
        RowLine(Icons.Filled.Upload, tr("Export data", "تصدير البيانات"), tr("Results and meds, in one file", "التحاليل والأدوية في ملف واحد"), true) { save.launch("health-${LocalDate.now()}.json") }
        RowLine(Icons.Filled.Download, tr("Import data", "استيراد البيانات"), tr("From a file Sihha exported; it replaces the current results and meds", "من ملف صدّره التطبيق، ويحل محل التحاليل والأدوية الحالية")) { load.launch(arrayOf("application/json")) }
        RowLine(Icons.Filled.Code, tr("Source code on GitHub", "الكود المصدري على GitHub"), "ibnkabed/sihha-app") { runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("https://github.com/ibnkabed/sihha-app"))) } }
    }
    if (status.isNotEmpty()) Small(status, color = look.ink)
    TextButton({ confirm = true }) { Text(tr("Delete all data", "حذف كل البيانات"), color = look.bad) }
    Small("Sihha ${BuildConfig.VERSION_NAME} · Copyright (c) 2026 IbnKabed")
    if (confirm) AlertDialog({ confirm = false }, { TextButton({ store.clear(); wellness.clear(); confirm = false }) { Text(tr("Delete", "حذف"), color = look.bad) } },
        dismissButton = { TextButton({ confirm = false }) { Text(tr("Cancel", "إلغاء")) } }, text = { Text(tr("Delete everything Sihha keeps on this phone?", "حذف كل بياناتك من هذا الجوال؟")) })
}

// ---- Forms

@Composable
fun Field(value: String, label: String, lines: Int = 1, number: Boolean = false, enabled: Boolean = true, modifier: Modifier = Modifier.fillMaxWidth(), set: (String) -> Unit) =
    OutlinedTextField(value, set, modifier, enabled, label = { Text(label) }, singleLine = lines == 1, minLines = lines, shape = RoundedCornerShape(14.dp),
        keyboardOptions = if (number) KeyboardOptions(keyboardType = KeyboardType.Decimal) else KeyboardOptions.Default,
        colors = OutlinedTextFieldDefaults.colors(unfocusedBorderColor = look.line, focusedContainerColor = look.card, unfocusedContainerColor = look.card))

/** A date shown in words; a press opens the calendar. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun DateField(label: String, date: LocalDate, set: (LocalDate) -> Unit) {
    var open by remember { mutableStateOf(false) }
    Row(Modifier.testTag("date").fillMaxWidth().heightIn(min = 56.dp).clickable(role = Role.Button) { open = true }.background(look.inner, RoundedCornerShape(14.dp)).padding(horizontal = 14.dp), verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f)) { Text(label, color = look.dim, fontSize = 12.sp); Text(shown(date)) }; Icon(Icons.Filled.Event, null, tint = look.accent)
    }
    if (open) {
        val state = rememberDatePickerState(date.atStartOfDay(ZoneOffset.UTC).toInstant().toEpochMilli())
        DatePickerDialog({ open = false }, { TextButton({ state.selectedDateMillis?.let { set(Instant.ofEpochMilli(it).atZone(ZoneOffset.UTC).toLocalDate()) }; open = false }) { Text(tr("Choose", "اختيار")) } },
            dismissButton = { TextButton({ open = false }) { Text(tr("Cancel", "إلغاء")) } }) { DatePicker(state) }
    }
}

@Composable
private fun FormDialog(title: String, valid: Boolean, done: () -> Unit, save: () -> Unit, content: @Composable ColumnScope.() -> Unit) =
    AlertDialog(done, { TextButton({ save(); done() }, enabled = valid) { Text(tr("Save", "حفظ"), fontWeight = FontWeight.Bold) } }, dismissButton = { TextButton(done) { Text(tr("Cancel", "إلغاء")) } }, title = { Text(title, fontSize = 20.sp, fontWeight = FontWeight.Bold) },
        text = { Column(Modifier.verticalScroll(rememberScrollState()), Arrangement.spacedBy(8.dp), content = content) }, shape = RoundedCornerShape(24.dp))

@Composable
fun AddResultDialog(store: Store, preset: String, done: () -> Unit) {
    val last = remember { preset.takeIf { it.isNotBlank() }?.let { store.seriesOf(it)?.latest } }
    var name by remember { mutableStateOf(preset) }
    var value by remember { mutableStateOf("") }
    var unit by remember { mutableStateOf(last?.unit ?: "") }
    var low by remember { mutableStateOf(last?.low?.let { fmt(it) } ?: "") }
    var high by remember { mutableStateOf(last?.high?.let { fmt(it) } ?: "") }
    var date by remember { mutableStateOf(LocalDate.now()) }
    var note by remember { mutableStateOf("") }
    val suggestions = remember(name) {
        if (name.length < 2 || preset.isNotBlank()) emptyList()
        else (store.series().map { CatalogTest(it.name, it.latest.unit, it.latest.low, it.latest.high) } + CATALOG).distinctBy { it.name.lowercase() }.filter { it.name.contains(name, true) && !it.name.equals(name, true) }.take(4)
    }
    FormDialog(tr("Add result", "إضافة نتيجة"), name.isNotBlank() && parseNumber(value) != null, done, {
        store.add(LabResult(test = name.trim(), value = parseNumber(value)!!, unit = unit.trim(), low = parseNumber(low), high = parseNumber(high), date = date, note = note.trim()))
    }) {
        Field(name, tr("Test", "التحليل"), enabled = preset.isBlank()) { name = it }
        suggestions.forEach { c -> AssistChip({ name = c.name; unit = c.unit; low = c.low?.let { fmt(it) } ?: ""; high = c.high?.let { fmt(it) } ?: "" }, { Text("${c.name} (${c.unit})") }) }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) { Field(value, tr("Value", "القيمة"), number = true, modifier = Modifier.weight(1f)) { value = it }; Field(unit, tr("Unit", "الوحدة"), modifier = Modifier.weight(1f)) { unit = it } }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) { Field(low, tr("Low limit", "الحد الأدنى"), number = true, modifier = Modifier.weight(1f)) { low = it }; Field(high, tr("High limit", "الحد الأعلى"), number = true, modifier = Modifier.weight(1f)) { high = it } }
        DateField(tr("Date", "التاريخ"), date) { date = it }
        Field(note, tr("Note", "ملاحظة")) { note = it }
    }
}

@Composable
private fun AddMedDialog(store: Store, done: () -> Unit) {
    var name by remember { mutableStateOf("") }
    var dose by remember { mutableStateOf("") }
    var schedule by remember { mutableStateOf("") }
    var supplement by remember { mutableStateOf(true) }
    FormDialog(tr("Add medication or supplement", "إضافة دواء أو مكمل"), name.isNotBlank(), done, { store.add(Med(name = name.trim(), dose = dose.trim(), schedule = schedule.trim(), supplement = supplement)) }) {
        Segments(listOf(true to tr("Supplement", "مكمل"), false to tr("Medication", "دواء")), supplement) { supplement = it }
        Field(name, tr("Name", "الاسم")) { name = it }
        Field(dose, tr("Dose", "الجرعة")) { dose = it }
        Field(schedule, tr("When (e.g. daily after lunch)", "الموعد (مثل: يوميًا بعد الغداء)")) { schedule = it }
    }
}

@Composable
private fun PlanDialog(wellness: Wellness, done: () -> Unit) {
    var title by remember { mutableStateOf("") }
    var due by remember { mutableStateOf(LocalDate.now().plusMonths(3)) }
    var note by remember { mutableStateOf("") }
    FormDialog(tr("Plan a test or visit", "خطّط فحصًا أو زيارة"), title.isNotBlank(), done, { wellness.addUpcoming(Upcoming(title = title.trim(), due = due, note = note.trim())) }) {
        Field(title, tr("What (e.g. Vitamin D re-test)", "ماذا (مثل: إعادة فيتامين د)")) { title = it }
        DateField(tr("When", "متى"), due) { due = it }
        Field(note, tr("Note", "ملاحظة")) { note = it }
    }
}
