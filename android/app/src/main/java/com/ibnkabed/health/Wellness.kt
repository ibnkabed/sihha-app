package com.ibnkabed.health

import android.content.Context
import androidx.activity.result.contract.ActivityResultContract
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.time.LocalDate
import java.util.UUID

/** The watch measures. */
enum class Metric(val en: String, val ar: String, val unit: String, val arUnit: String) {
    STEPS("Steps", "الخطوات", "steps", "خطوة"),
    SLEEP("Sleep", "النوم", "h", "ساعة"),
    HEART("Heart rate", "القلب", "bpm", "نبضة"),
    RESTING_HEART("Resting heart rate", "نبض الراحة", "bpm", "نبضة"),
    EXERCISE("Exercise", "التمارين", "min", "دقيقة"),
    STRESS("Stress", "التوتر", "score", "من 100"),
    OXYGEN("Blood oxygen", "الأكسجين", "%", "%"),
    BREATHING("Breathing rate", "التنفس", "/min", "نفس/د"),
    SKIN_TEMP("Skin temperature", "حرارة الجلد", "°C", "°م");

    val label get() = if (Lang.arabic) ar else en
    val unitText get() = if (Lang.arabic) arUnit else unit
    /** Bars for what adds up over a day, a line for what is measured. */
    val addsUp get() = this == STEPS || this == SLEEP || this == EXERCISE
}

data class DayValue(val date: LocalDate, val value: Double)

/** Where watch data comes from. */
interface HealthSource {
    val name: String
    /** Metrics this source can provide at all. */
    val metrics: List<Metric>
    /** True when the platform service exists on this phone. */
    fun available(context: Context): Boolean
    suspend fun granted(): Boolean
    /** The permission request the UI launches; its result tells whether access was granted. */
    fun permissionContract(): ActivityResultContract<Unit, Boolean>
    /** One value per day for the last [days] days (missing days are absent). */
    suspend fun read(metric: Metric, days: Int): List<DayValue>
}

/** Follow-ups and re-tests the user plans («القادم»). */
data class Upcoming(val id: String = UUID.randomUUID().toString(), val title: String, val due: LocalDate, val note: String = "", val done: Boolean = false)

/** The medical profile («الملف الطبي»). */
data class MedicalProfile(
    val bloodType: String = "", val conditions: String = "", val allergies: String = "",
    val doctors: String = "", val notes: String = "",
)

/** Cached daily values (from the source or an imported file), so the data section works offline. */
class Wellness(context: Context) {
    private val file = File(context.filesDir, "wellness.json")
    val upcoming = mutableStateListOf<Upcoming>()
    val profile = mutableStateOf(MedicalProfile())
    val cache = mutableStateOf<Map<Metric, List<DayValue>>>(emptyMap())
    val syncedAt = mutableStateOf("")
    val goals = mutableStateOf(Goals())

    init { load() }

    fun addUpcoming(u: Upcoming) { upcoming.add(u); save() }
    fun updateUpcoming(u: Upcoming) { val i = upcoming.indexOfFirst { it.id == u.id }; if (i >= 0) upcoming[i] = u; save() }
    fun removeUpcoming(u: Upcoming) { upcoming.removeAll { it.id == u.id }; save() }
    fun setGoals(g: Goals) { goals.value = g; save() }
    fun clear() { upcoming.clear(); profile.value = MedicalProfile(); cache.value = emptyMap(); syncedAt.value = ""; goals.value = Goals(); save() }
    fun setProfile(p: MedicalProfile) { profile.value = p; save() }

    fun putSeries(data: Map<Metric, List<DayValue>>, stamp: String) {
        // older days stay, so the months add up
        cache.value = cache.value + data.mapValues { (m, v) -> (cache.value[m].orEmpty() + v).associateBy { it.date }.values.sortedBy { it.date } }
        syncedAt.value = stamp
        save()
    }

    /** Imports a JSON file {"metric": [{"date": "YYYY-MM-DD", "value": n}]} or CSV lines `metric,date,value`. */
    fun importText(text: String): Int {
        val out = mutableMapOf<Metric, MutableList<DayValue>>()
        val t = text.trim()
        if (t.startsWith("{")) {
            val o = JSONObject(t)
            for (key in o.keys()) {
                val m = Metric.entries.firstOrNull { it.name.equals(key, true) || it.en.equals(key, true) } ?: continue
                val a = o.getJSONArray(key)
                for (i in 0 until a.length()) {
                    val r = a.getJSONObject(i)
                    out.getOrPut(m) { mutableListOf() }.add(DayValue(LocalDate.parse(r.getString("date")), r.getDouble("value")))
                }
            }
        } else {
            t.lines().forEach { line ->
                val p = line.split(',').map { it.trim() }
                val m = Metric.entries.firstOrNull { it.name.equals(p.getOrNull(0), true) || it.en.equals(p.getOrNull(0), true) } ?: return@forEach
                runCatching { out.getOrPut(m) { mutableListOf() }.add(DayValue(LocalDate.parse(p[1]), p[2].toDouble())) }
            }
        }
        putSeries(out, tr("file ", "ملف ") + LocalDate.now())
        return out.values.sumOf { it.size }
    }

    private fun save() {
        val o = JSONObject()
        o.put("upcoming", JSONArray().apply {
            upcoming.forEach { u -> put(JSONObject().put("id", u.id).put("title", u.title).put("due", u.due.toString()).put("note", u.note).put("done", u.done)) }
        })
        val p = profile.value
        o.put("profile", JSONObject().put("bloodType", p.bloodType).put("conditions", p.conditions).put("allergies", p.allergies)
            .put("doctors", p.doctors).put("notes", p.notes))
        o.put("cache", JSONObject().apply {
            cache.value.forEach { (m, list) -> put(m.name, JSONArray().apply { list.forEach { put(JSONObject().put("date", it.date.toString()).put("value", it.value)) } }) }
        })
        o.put("syncedAt", syncedAt.value)
        goals.value.let { o.put("goals", JSONObject().put("steps", it.steps).put("sleep", it.sleep).put("exercise", it.exercise)) }
        val tmp = File(file.parentFile, "wellness.json.tmp")
        tmp.writeText(o.toString()); tmp.renameTo(file)
    }

    private fun load() {
        if (!file.exists()) return
        runCatching {
            val o = JSONObject(file.readText())
            o.optJSONArray("upcoming")?.let { a ->
                for (i in 0 until a.length()) {
                    val u = a.getJSONObject(i)
                    upcoming.add(Upcoming(u.getString("id"), u.getString("title"), LocalDate.parse(u.getString("due")), u.optString("note"), u.optBoolean("done")))
                }
            }
            o.optJSONObject("profile")?.let { p ->
                profile.value = MedicalProfile(p.optString("bloodType"), p.optString("conditions"), p.optString("allergies"), p.optString("doctors"), p.optString("notes"))
            }
            o.optJSONObject("cache")?.let { c ->
                cache.value = c.keys().asSequence().mapNotNull { k ->
                    val m = Metric.entries.firstOrNull { it.name == k } ?: return@mapNotNull null
                    val a = c.getJSONArray(k)
                    m to (0 until a.length()).map { DayValue(LocalDate.parse(a.getJSONObject(it).getString("date")), a.getJSONObject(it).getDouble("value")) }
                }.toMap()
            }
            syncedAt.value = o.optString("syncedAt")
            o.optJSONObject("goals")?.let { goals.value = Goals(it.optDouble("steps", 10_000.0), it.optDouble("sleep", 7.0), it.optDouble("exercise", 30.0)) }
        }
    }
}

/** Mean of the last 7 days and of the 7 before, for the home cards. */
fun weekMeans(list: List<DayValue>): Pair<Double?, Double?> {
    val today = LocalDate.now()
    val thisWeek = list.filter { it.date > today.minusDays(7) }.map { it.value }
    val lastWeek = list.filter { it.date <= today.minusDays(7) && it.date > today.minusDays(14) }.map { it.value }
    return (thisWeek.takeIf { it.isNotEmpty() }?.average()) to (lastWeek.takeIf { it.isNotEmpty() }?.average())
}
