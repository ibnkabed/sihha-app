package com.ibnkabed.health

import java.time.DayOfWeek
import java.time.LocalDate
import java.time.YearMonth
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit
import java.util.Locale
import kotlin.math.abs

/** English or Arabic, following the phone's language (set whenever the activity starts). */
object Lang { @Volatile var arabic = false }

fun tr(en: String, ar: String) = if (Lang.arabic) ar else en

/** What the user aims for each day. The other measures are compared with the user's own usual, never with a medical limit. */
data class Goals(val steps: Double = 10_000.0, val sleep: Double = 7.0, val exercise: Double = 30.0) {
    fun of(m: Metric): Double? = when (m) { Metric.STEPS -> steps; Metric.SLEEP -> sleep; Metric.EXERCISE -> exercise; else -> null }
}

enum class Tone { GOOD, NEAR, FAR, PLAIN }

fun Metric.format(v: Double): String = when (this) {
    Metric.STEPS -> "%,.0f".format(Locale.US, v)
    Metric.SLEEP -> Math.round(v * 60).let { "%d:%02d".format(Locale.US, it / 60, it % 60) }
    Metric.OXYGEN, Metric.SKIN_TEMP, Metric.BREATHING -> "%.1f".format(Locale.US, v)
    else -> "%.0f".format(Locale.US, v)
}

fun tone(v: Double, goal: Double?, usual: Double?): Tone = when {
    goal != null && goal > 0 -> if (v >= goal) Tone.GOOD else if (v >= goal * 0.6) Tone.NEAR else Tone.FAR
    usual == null || usual == 0.0 -> Tone.PLAIN
    abs(v - usual) / abs(usual) <= 0.08 -> Tone.GOOD
    else -> Tone.NEAR
}

/** The mean of the four weeks before this one, or null with less than a week of days in them. */
fun usual(list: List<DayValue>): Double? {
    val today = LocalDate.now()
    val before = list.filter { ChronoUnit.DAYS.between(it.date, today) in 7..34 }.map { it.value }
    return if (before.size < 7) null else before.average()
}

/** One sentence about what moved most from the user's own usual this week. A fact from the data, not a judgement. */
fun changeFromUsual(cache: Map<Metric, List<DayValue>>): String? {
    val moved = Metric.entries.mapNotNull { m ->
        val list = cache[m] ?: return@mapNotNull null
        val now = weekMeans(list).first ?: return@mapNotNull null
        val base = usual(list)?.takeIf { it != 0.0 } ?: return@mapNotNull null
        m to (now - base) / abs(base) * 100
    }
    if (moved.isEmpty()) return null
    val (m, change) = moved.filter { abs(it.second) >= 10 }.maxByOrNull { abs(it.second) } ?: return tr("This week is close to your usual.", "أسبوعك قريب من معتادك.")
    val p = "%.0f".format(Locale.US, abs(change))
    return if (change > 0) tr("${m.en}: $p% above your usual this week.", "${m.ar}: أعلى من معتادك هذا الأسبوع بنسبة $p%.")
    else tr("${m.en}: $p% below your usual this week.", "${m.ar}: أقل من معتادك هذا الأسبوع بنسبة $p%.")
}

private fun dates(en: String, ar: String) = DateTimeFormatter.ofPattern(if (Lang.arabic) ar else en, if (Lang.arabic) Locale.forLanguageTag("ar-SA-u-nu-latn-ca-gregory") else Locale.US).withDecimalStyle(java.time.format.DecimalStyle.STANDARD)
fun shown(d: LocalDate): String = d.format(dates("d MMM yyyy", "d MMMM yyyy"))
fun shownShort(d: LocalDate): String = d.format(dates("d MMM", "d MMMM"))
fun monthName(m: YearMonth): String = m.atDay(1).format(dates("LLLL yyyy", "LLLL yyyy"))
/** Empty places before day 1, with the week starting on Sunday. */
fun lead(m: YearMonth) = m.atDay(1).dayOfWeek.let { if (it == DayOfWeek.SUNDAY) 0 else it.value }
fun weekdays() = if (Lang.arabic) listOf("أحد", "اثنين", "ثلاثاء", "أربعاء", "خميس", "جمعة", "سبت") else listOf("Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat")

/** «1 result, 2 results», and the Arabic forms of the number. */
fun counted(n: Int, en: String, enMany: String, one: String, two: String, few: String, many: String) =
    if (!Lang.arabic) "$n ${if (n == 1) en else enMany}" else when (n) { 1 -> one; 2 -> two; in 3..10 -> "$n $few"; else -> "$n $many" }
fun testsWord(n: Int) = counted(n, "test", "tests", "تحليل واحد", "تحليلان", "تحاليل", "تحليلًا")

fun daysAway(due: LocalDate): String {
    val n = ChronoUnit.DAYS.between(LocalDate.now(), due).toInt()
    return if (n < 0) tr("overdue", "متأخر") else if (n == 0) tr("today", "اليوم") else tr("in ", "بعد ") + counted(n, "day", "days", "يوم", "يومين", "أيام", "يومًا")
}

/** Where a value sits against the lab's own range, as shares of a bar. */
data class RangeScale(val from: Float, val to: Float, val dot: Float)

fun rangeScale(r: LabResult): RangeScale? {
    val lo = r.low ?: r.high ?: return null
    val hi = r.high ?: lo
    val v = r.value
    val span = if (r.low != null && r.high != null && hi > lo) hi - lo else maxOf(abs(lo) * 0.6, abs(v - lo), 0.001)
    val start = minOf(v, lo) - span * 0.35
    val all = maxOf(v, hi) + span * 0.35 - start
    return RangeScale(if (r.low == null) 0f else ((lo - start) / all).toFloat(), if (r.high == null) 1f else ((hi - start) / all).toFloat(), ((v - start) / all).toFloat().coerceIn(0.03f, 0.97f))
}
