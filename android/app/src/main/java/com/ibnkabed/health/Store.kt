package com.ibnkabed.health

import android.content.Context
import androidx.compose.runtime.mutableStateListOf
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.time.LocalDate
import java.util.Locale
import java.util.UUID
import kotlin.math.abs

/** One lab value as printed on a report. Reference limits come from the user's own lab report. */
data class LabResult(
    val id: String = UUID.randomUUID().toString(),
    val test: String,
    val value: Double,
    val unit: String,
    val low: Double?,
    val high: Double?,
    val date: LocalDate,
    val note: String = "",
)

data class Med(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val dose: String,
    val schedule: String,
    val supplement: Boolean,
    val active: Boolean = true,
)

enum class Level { LOW, NORMAL, HIGH, UNKNOWN }

fun LabResult.level(): Level = when {
    low == null && high == null -> Level.UNKNOWN
    low != null && value < low -> Level.LOW
    high != null && value > high -> Level.HIGH
    else -> Level.NORMAL
}

/** Common tests with typical adult ranges, only to prefill the form; the user's own report always wins. */
data class CatalogTest(val name: String, val unit: String, val low: Double?, val high: Double?)

val CATALOG = listOf(
    CatalogTest("Vitamin D (25-OH)", "ng/mL", 30.0, 100.0),
    CatalogTest("Vitamin B12", "pg/mL", 200.0, 900.0),
    CatalogTest("Ferritin", "ng/mL", 30.0, 400.0),
    CatalogTest("Hemoglobin", "g/dL", 13.5, 17.5),
    CatalogTest("HbA1c", "%", 4.0, 5.6),
    CatalogTest("Fasting glucose", "mg/dL", 70.0, 99.0),
    CatalogTest("LDL cholesterol", "mg/dL", null, 100.0),
    CatalogTest("HDL cholesterol", "mg/dL", 40.0, null),
    CatalogTest("Triglycerides", "mg/dL", null, 150.0),
    CatalogTest("TSH", "mIU/L", 0.4, 4.0),
    CatalogTest("Creatinine", "mg/dL", 0.7, 1.3),
    CatalogTest("ALT", "U/L", 7.0, 56.0),
    CatalogTest("CRP", "mg/L", null, 5.0),
    CatalogTest("Uric acid", "mg/dL", 3.4, 7.0),
)

/** A test's history, newest last. */
data class TestSeries(val name: String, val results: List<LabResult>) {
    val latest get() = results.last()
    val outside get() = latest.level() == Level.LOW || latest.level() == Level.HIGH
    val previous get() = results.getOrNull(results.size - 2)
    /** Percent change from the previous value, or null with one value. */
    val change: Double? get() = previous?.let { p -> if (p.value == 0.0) null else (latest.value - p.value) / abs(p.value) * 100 }
}

class Store(context: Context) {
    private val file = File(context.filesDir, "health.json")
    val results = mutableStateListOf<LabResult>()
    val meds = mutableStateListOf<Med>()

    init { load() }

    fun series(): List<TestSeries> = results.groupBy { it.test.trim().lowercase() }
        .map { (_, list) -> TestSeries(list.first().test.trim(), list.sortedBy { it.date }) }
        .sortedWith(compareBy<TestSeries> { it.latest.level() == Level.NORMAL || it.latest.level() == Level.UNKNOWN }
            .thenByDescending { it.latest.date })

    fun seriesOf(name: String) = series().firstOrNull { it.name.equals(name, ignoreCase = true) }

    fun add(r: LabResult) { results.add(r); save() }
    fun remove(r: LabResult) { results.removeAll { it.id == r.id }; save() }
    fun add(m: Med) { meds.add(m); save() }
    fun update(m: Med) { val i = meds.indexOfFirst { it.id == m.id }; if (i >= 0) meds[i] = m; save() }
    fun remove(m: Med) { meds.removeAll { it.id == m.id }; save() }
    fun clear() { results.clear(); meds.clear(); save() }

    fun exportJson(): String = toJson().toString(2)

    fun importJson(text: String) {
        val o = JSONObject(text)
        val before = results.toList() to meds.toList()
        results.clear(); meds.clear()
        try { fromJson(o) } catch (e: Exception) {      // not Sihha's file: what was kept stays
            results.clear(); meds.clear(); results.addAll(before.first); meds.addAll(before.second); throw e
        }
        save()
    }

    private fun toJson() = JSONObject().apply {
        put("version", 1)
        put("results", JSONArray().apply {
            results.forEach { r ->
                put(JSONObject().apply {
                    put("id", r.id); put("test", r.test); put("value", r.value); put("unit", r.unit)
                    r.low?.let { put("low", it) }; r.high?.let { put("high", it) }
                    put("date", r.date.toString()); put("note", r.note)
                })
            }
        })
        put("meds", JSONArray().apply {
            meds.forEach { m ->
                put(JSONObject().apply {
                    put("id", m.id); put("name", m.name); put("dose", m.dose); put("schedule", m.schedule)
                    put("supplement", m.supplement); put("active", m.active)
                })
            }
        })
    }

    private fun fromJson(o: JSONObject) {
        o.optJSONArray("results")?.let { a ->
            for (i in 0 until a.length()) {
                val r = a.getJSONObject(i)
                results.add(LabResult(
                    id = r.optString("id", UUID.randomUUID().toString()),
                    test = r.getString("test"), value = r.getDouble("value"), unit = r.optString("unit"),
                    low = if (r.has("low")) r.getDouble("low") else null,
                    high = if (r.has("high")) r.getDouble("high") else null,
                    date = LocalDate.parse(r.getString("date")), note = r.optString("note"),
                ))
            }
        }
        o.optJSONArray("meds")?.let { a ->
            for (i in 0 until a.length()) {
                val m = a.getJSONObject(i)
                meds.add(Med(
                    id = m.optString("id", UUID.randomUUID().toString()), name = m.getString("name"),
                    dose = m.optString("dose"), schedule = m.optString("schedule"),
                    supplement = m.optBoolean("supplement"), active = m.optBoolean("active", true),
                ))
            }
        }
    }

    private fun load() {
        if (!file.exists()) return
        runCatching { fromJson(JSONObject(file.readText())) }
    }

    private fun save() {
        val tmp = File(file.parentFile, "health.json.tmp")
        tmp.writeText(toJson().toString())
        tmp.renameTo(file)
    }
}

data class SummaryPart(val title: String, val lines: List<String>)

/** The visit summary without any model: what is out of range, what moved, what is taken, and the profile. */
fun summaryParts(store: Store, p: MedicalProfile): List<SummaryPart> {
    val series = store.series()
    fun part(title: String, lines: List<String>) = SummaryPart(title, lines.ifEmpty { listOf(tr("Nothing", "لا شيء")) })
    val profile = listOf(tr("Blood type", "فصيلة الدم") to p.bloodType, tr("Conditions", "الحالات المرضية") to p.conditions, tr("Allergies", "الحساسية") to p.allergies)
        .filter { it.second.isNotBlank() }.map { "${it.first}: ${it.second}" }
    return listOf(
        part(tr("Out of range (latest)", "خارج المدى (آخر قيمة)"), series.filter { it.outside }.map { t -> "${t.name}: ${fmt(t.latest.value)} ${t.latest.unit} (${rangeText(t.latest)}) — ${t.latest.date}" }),
        part(tr("Changed 10% or more since last time", "تغيّر 10% أو أكثر منذ المرة السابقة"), series.mapNotNull { t ->
            t.change?.takeIf { abs(it) >= 10 }?.let { c -> "${t.name}: ${fmt(t.previous!!.value)} → ${fmt(t.latest.value)} ${t.latest.unit} (${signed(c)}%)" }
        }),
        part(tr("Taking now", "أتناوله الآن"), store.meds.filter { it.active }.map { m -> listOf("${m.name} ${m.dose}".trim(), m.schedule).filter { it.isNotBlank() }.joinToString(" — ") }),
    ) + if (profile.isEmpty()) emptyList() else listOf(SummaryPart(tr("Medical profile", "الملف الطبي"), profile))
}

fun ruleSummary(store: Store, p: MedicalProfile) = summaryParts(store, p).joinToString("\n\n") { x -> (listOf(x.title) + x.lines.map { "• $it" }).joinToString("\n") }

/** Numbers are always written with the digits 0-9, whatever the phone's language. */
fun fmt(v: Double): String = if (v == Math.floor(v) && abs(v) < 1e7) v.toLong().toString() else "%.2f".format(Locale.US, v).trimEnd('0').trimEnd('.')
fun signed(v: Double) = (if (v > 0) "+" else "") + "%.0f".format(Locale.US, v)
fun rangeText(r: LabResult) = when {
    r.low != null && r.high != null -> "${fmt(r.low)}–${fmt(r.high)}"
    r.low != null -> "≥ ${fmt(r.low)}"
    r.high != null -> "≤ ${fmt(r.high)}"
    else -> "—"
}

/** Reads a number typed with Western or Arabic digits and either decimal mark. */
fun parseNumber(text: String): Double? = buildString {
    text.trim().forEach { c ->
        when (c) {
            in '\u0660'..'\u0669' -> append('0' + (c - '\u0660')); in '\u06F0'..'\u06F9' -> append('0' + (c - '\u06F0'))
            '\u066B', ',', '،' -> append('.'); else -> append(c)
        }
    }
}.toDoubleOrNull()?.takeIf { it.isFinite() }
