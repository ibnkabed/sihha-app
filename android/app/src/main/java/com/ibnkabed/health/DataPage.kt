package com.ibnkabed.health

import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowLeft
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.Insights
import androidx.compose.material.icons.filled.Sync
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextMeasurer
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch
import java.time.LocalDateTime
import java.time.YearMonth
import java.time.format.DateTimeFormatter
import java.util.Locale
import kotlin.math.abs
import kotlin.math.ceil
import kotlin.math.floor
import kotlin.math.log10
import kotlin.math.pow

/** Reads every measure for the last 30 days from the source; returns how many had data. */
suspend fun syncAll(source: HealthSource, wellness: Wellness): Int {
    val got = source.metrics.associateWith { runCatching { source.read(it, 30) }.getOrDefault(emptyList()) }.filterValues { it.isNotEmpty() }
    wellness.putSeries(got, LocalDateTime.now().format(DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm", Locale.US)))
    return got.size
}

/** One measure, one month: the number, its chart, and a calendar with a ring for every day. */
@Composable
fun DataPage(wellness: Wellness, source: HealthSource?, way: Way) = PageOf(tr("Data", "البيانات")) {
    val cache = wellness.cache.value
    val known = Metric.entries.filter { cache[it].orEmpty().isNotEmpty() }
    val months = remember(cache) { cache.values.flatten().map { YearMonth.from(it.date) }.distinct().sorted() }
    var month by remember { mutableStateOf<YearMonth?>(null) }
    var day by remember { mutableStateOf<Int?>(null) }
    if (known.isEmpty()) EmptyCard(Icons.Filled.Insights, tr("Every day in one place", "كل يوم في مكان واحد"),
        tr("Bring your data from HUAWEI Health, or from a file. It stays on this phone.", "اجلب بياناتك من HUAWEI Health أو من ملف، وتبقى في هذا الجوال."))
    else {
        val metric = way.metric.takeIf { it in known } ?: known[0]
        val shown = month?.takeIf { it in months } ?: months.last()
        val at = months.indexOf(shown)
        val list = rememberLazyListState()
        LaunchedEffect(metric) { list.animateScrollToItem((known.indexOf(metric) - 1).coerceAtLeast(0)) }
        LazyRow(state = list, horizontalArrangement = Arrangement.spacedBy(7.dp)) {
            items(known, key = { it.name }) { m ->
                val on = m == metric
                Row(Modifier.testTag("metric-${m.name}").heightIn(min = 46.dp).clip(CircleShape).background(if (on) look.accent else look.card).border(1.dp, if (on) look.accent else look.line, CircleShape)
                    .clickable(role = Role.Tab) { way.metric = m; day = null }.padding(horizontal = 14.dp), Arrangement.spacedBy(6.dp), Alignment.CenterVertically) {
                    val c = if (on) look.onAccent else look.dim
                    Icon(m.icon(), null, Modifier.size(18.dp), tint = c); Text(m.label, color = c, fontSize = 14.sp, fontWeight = if (on) FontWeight.SemiBold else FontWeight.Normal)
                }
            }
        }
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Step(Icons.AutoMirrored.Filled.KeyboardArrowLeft, tr("Previous month", "الشهر السابق"), at > 0) { month = months[at - 1]; day = null }
            Text(monthName(shown), Modifier.weight(1f), fontSize = 17.sp, fontWeight = FontWeight.SemiBold, textAlign = androidx.compose.ui.text.style.TextAlign.Center)
            Step(Icons.AutoMirrored.Filled.KeyboardArrowRight, tr("Next month", "الشهر التالي"), at < months.lastIndex) { month = months[at + 1]; day = null }
        }
        MonthCard(metric, shown, cache[metric].orEmpty(), wellness.goals.value.of(metric), day) { day = it }
    }
    SourceCard(wellness, source)
}

@Composable
private fun Step(icon: ImageVector, name: String, on: Boolean, click: () -> Unit) =
    Box(Modifier.size(46.dp).clip(RoundedCornerShape(12.dp)).background(look.card).border(1.dp, look.line, RoundedCornerShape(12.dp)).clickable(on, role = Role.Button, onClick = click), Alignment.Center) {
        Icon(icon, name, tint = if (on) look.ink else look.dim.copy(alpha = 0.4f))
    }

@Composable
private fun SourceCard(wellness: Wellness, source: HealthSource?) = Panel {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var status by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    val available = remember(source) { source?.available(context) == true }
    fun sync(s: HealthSource) = scope.launch {
        busy = true
        status = if (syncAll(s, wellness) == 0) tr("No data came back. Check Sihha's access in HUAWEI Health.", "لم تصل بيانات. راجع صلاحية صحة في HUAWEI Health.") else tr("Updated", "تحدّثت البيانات")
        busy = false
    }
    val ask = source?.let { s -> rememberLauncherForActivityResult(s.permissionContract()) { ok -> if (ok) sync(s) else status = tr("Access was not granted.", "لم تُمنح الصلاحية.") } }
    val importer = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        uri?.let { u ->
            runCatching { context.contentResolver.openInputStream(u)?.use { wellness.importText(it.readBytes().decodeToString()) } ?: 0 }
                .onSuccess { n -> status = tr("Imported ", "استُوردت ") + counted(n, "value", "values", "قيمة واحدة", "قيمتان", "قيم", "قيمة") }.onFailure { status = tr("This file could not be read.", "تعذّرت قراءة هذا الملف.") }
        }
    }
    Row(horizontalArrangement = Arrangement.spacedBy(11.dp), verticalAlignment = Alignment.CenterVertically) {
        RoundIcon(Icons.Filled.Sync)
        Column {
            Text(source?.name ?: "—", fontWeight = FontWeight.SemiBold)
            Small(if (!available) tr("Not on this phone. You can import a file.", "غير متاح على هذا الجوال. يمكنك استيراد ملف.")
                else if (wellness.syncedAt.value.isBlank()) tr("Not synced yet", "لم تُجلب البيانات بعد") else tr("Last update: ", "آخر تحديث: ") + wellness.syncedAt.value)
        }
    }
    Row(Modifier.padding(vertical = 10.dp), Arrangement.spacedBy(8.dp)) {
        if (source != null && available) MainButton(if (busy) tr("Syncing…", "يجلب الآن…") else tr("Sync", "اجلب الآن"), Modifier.weight(1f), enabled = !busy) { scope.launch { if (source.granted()) sync(source) else ask?.launch(Unit) } }
        MainButton(tr("Import file", "استيراد ملف"), Modifier.weight(1f), true) { importer.launch(arrayOf("application/json", "text/*")) }
    }
    if (status.isNotEmpty()) Text(status, Modifier.padding(bottom = 6.dp), fontSize = 14.sp)
    Small(tr("A file has lines of metric,date,value, like STEPS,2026-11-28,8000.", "الملف أسطر بصيغة metric,date,value مثل STEPS,2026-11-28,8000."))
}

@Composable
private fun MonthCard(m: Metric, month: YearMonth, list: List<DayValue>, goal: Double?, day: Int?, choose: (Int?) -> Unit) = Panel {
    val values = remember(list, month) { list.filter { YearMonth.from(it.date) == month }.sortedBy { it.date } }
    if (values.isEmpty()) { Text(tr("No data in this month", "لا بيانات في هذا الشهر"), Modifier.fillMaxWidth().padding(vertical = 60.dp), color = look.dim, textAlign = androidx.compose.ui.text.style.TextAlign.Center); return@Panel }
    val base = if (goal == null) usual(list) else null
    val one = values.firstOrNull { it.date.dayOfMonth == day }
    val average = values.map { it.value }.average()
    val v = one?.value ?: average
    Row(horizontalArrangement = Arrangement.spacedBy(11.dp), verticalAlignment = Alignment.CenterVertically) {
        RoundIcon(m.icon())
        Column {
            Row(verticalAlignment = Alignment.Bottom) {
                Text(m.format(v), Modifier.testTag("bigNumber").alignByBaseline(), fontSize = 28.sp, fontWeight = FontWeight.Bold); Spacer(Modifier.width(5.dp)); Small(m.unitText, Modifier.alignByBaseline())
            }
            Small(one?.let { shown(it.date) } ?: tr("Daily average", "المتوسط اليومي"))
        }
    }
    if (goal != null && goal > 0) {
        Box(Modifier.padding(top = 8.dp).fillMaxWidth().height(7.dp).clip(CircleShape).background(look.track)) { Box(Modifier.fillMaxWidth((v / goal).toFloat().coerceIn(0f, 1f)).fillMaxHeight().background(tone(v, goal, null).color)) }
        val met = values.count { it.value >= goal }
        Small(tr("Goal ${m.format(goal)} met on $met of ${values.size} days", "بلغت هدف ${m.format(goal)} في $met من ${values.size} يومًا"), Modifier.padding(top = 5.dp))
    }
    MonthChart(m, month, values, goal, base, day, choose)
    if (goal != null || base != null) Small(if (goal != null) tr("The dashed line is your goal.", "الخط المتقطع هدفك.") else tr("The dashed line is your usual.", "الخط المتقطع معتادك."))
    val high = values.maxBy { it.value }; val low = values.minBy { it.value }
    Row(Modifier.padding(vertical = 10.dp), Arrangement.spacedBy(6.dp)) {
        Tile(tr("Average", "المتوسط"), m.format(average), day == null) { choose(null) }
        Tile(tr("Highest", "الأعلى"), m.format(high.value), day == high.date.dayOfMonth) { choose(high.date.dayOfMonth) }
        Tile(tr("Lowest", "الأدنى"), m.format(low.value), day == low.date.dayOfMonth) { choose(low.date.dayOfMonth) }
    }
    Row { weekdays().forEach { Text(it, Modifier.weight(1f), color = look.dim, fontSize = 11.sp, maxLines = 1, textAlign = androidx.compose.ui.text.style.TextAlign.Center) } }
    val byDay = values.associateBy { it.date.dayOfMonth }
    (List(lead(month)) { 0 } + (1..month.lengthOfMonth())).chunked(7).forEach { week ->
        Row {
            week.forEach { d ->
                val x = byDay[d]
                Box(Modifier.weight(1f).height(44.dp).clip(RoundedCornerShape(12.dp)).background(if (d != 0 && d == day) look.inner else Color.Transparent).let {
                    if (x == null) it else it.testTag("day-$d").clickable(role = Role.Button) { choose(if (day == d) null else d) }.semantics { contentDescription = "${shownShort(x.date)}: ${m.format(x.value)} ${m.unitText}" }
                }, Alignment.Center) {
                    if (x != null) Ring(goal?.let { x.value / it } ?: if (m.addsUp) x.value / high.value else 1.0, tone(x.value, goal, base).color, 3.5.dp, Modifier.size(37.dp))
                    if (d != 0) Text("$d", color = if (x == null) look.dim.copy(alpha = 0.6f) else look.ink, fontSize = 12.sp)
                }
            }
            repeat(7 - week.size) { Spacer(Modifier.weight(1f)) }
        }
    }
}

@Composable
private fun RowScope.Tile(title: String, value: String, on: Boolean, click: () -> Unit) =
    Column(Modifier.weight(1f).clip(RoundedCornerShape(12.dp)).background(look.inner).border(1.5.dp, if (on) look.accent else Color.Transparent, RoundedCornerShape(12.dp)).clickable(role = Role.Button, onClick = click).padding(horizontal = 10.dp, vertical = 8.dp)) {
        Text(title, color = look.dim, fontSize = 12.sp); Text(value, fontSize = 16.sp, fontWeight = FontWeight.Bold, maxLines = 1)
    }

/** Round numbers for an axis: about four of them between the two ends. */
fun ticks(low: Double, high: Double): List<Double> {
    val raw = (high - low) / 3.5
    if (raw <= 0 || !raw.isFinite()) return listOf(low)
    val ten = 10.0.pow(floor(log10(raw)))
    val step = listOf(1.0, 2.0, 2.5, 5.0, 10.0).map { it * ten }.first { it >= raw }
    return generateSequence(ceil(low / step) * step) { it + step }.takeWhile { it <= high + step * 1e-9 }.toList()
}

/** The frame both charts share: horizontal lines with their numbers on the left. Returns where a value sits. */
fun DrawScope.axis(text: TextMeasurer, style: TextStyle, line: Color, low: Double, high: Double, left: Float, bottom: Float): (Double) -> Float {
    val y = { v: Double -> (bottom - (bottom - 6.dp.toPx()) * ((v - low) / (high - low))).toFloat() }
    ticks(low, high).forEach { t ->
        val label = text.measure(if (t >= 10_000) fmt(t / 1000) + "k" else fmt(t), style)
        drawLine(line, Offset(left, y(t)), Offset(size.width, y(t)), 1.dp.toPx())
        drawText(label, topLeft = Offset(left - label.size.width - 6.dp.toPx(), (y(t) - label.size.height / 2).coerceAtLeast(0f)))
    }
    return y
}

/** One month of a measure, day by day. A finger on it reads each day. */
@Composable
private fun MonthChart(m: Metric, month: YearMonth, values: List<DayValue>, goal: Double?, usual: Double?, day: Int?, read: (Int?) -> Unit) {
    val text = rememberTextMeasurer(); val p = look; val style = TextStyle(color = p.dim, fontSize = 11.sp)
    val colors = values.map { tone(it.value, goal, usual).color }
    val top = maxOf(values.maxOf { it.value }, goal ?: 0.0); val least = values.minOf { it.value }
    val span = maxOf(top - least, abs(top) * 0.05, 1.0)
    val low = if (m.addsUp) 0.0 else least - span * 0.3; val high = if (m.addsUp) maxOf(top * 1.08, 1.0) else top + span * 0.3
    val n = month.lengthOfMonth()
    Canvas(Modifier.padding(vertical = 10.dp).fillMaxWidth().height(180.dp).pointerInput(values) {
        val left = 38.dp.toPx()
        detectHorizontalDragGestures { change, _ ->
            val at = (change.position.x - left) / ((size.width - left) / (n + 1))
            read(values.minBy { abs(it.date.dayOfMonth - at) }.date.dayOfMonth)
        }
    }) {
        val left = 38.dp.toPx(); val bottom = size.height - 18.dp.toPx(); val step = (size.width - left) / (n + 1)
        val y = axis(text, style, p.line, low, high, left, bottom)
        fun x(d: Int) = left + step * d
        listOf(1, 8, 15, 22, 29).filter { it <= n }.forEach { d -> val l = text.measure("$d", style); drawText(l, topLeft = Offset(x(d) - l.size.width / 2, bottom + 3.dp.toPx())) }
        val pts = values.map { Offset(x(it.date.dayOfMonth), y(it.value)) }
        if (m.addsUp) { val w = 7.dp.toPx().coerceAtMost(step * 0.75f); pts.forEachIndexed { i, o -> drawRoundRect(colors[i], Offset(o.x - w / 2, o.y), Size(w, bottom - o.y), CornerRadius(3.dp.toPx())) } } else {
            drawPath(Path().apply { pts.forEachIndexed { i, o -> if (i == 0) moveTo(o.x, o.y) else lineTo(o.x, o.y) } }, p.accent, style = Stroke(2.5.dp.toPx()))
            pts.forEach { drawCircle(p.accent, 2.6.dp.toPx(), it) }
        }
        (goal ?: usual)?.takeIf { it > low && it < high }?.let { drawLine(p.dim, Offset(left, y(it)), Offset(size.width, y(it)), 1.2.dp.toPx(), pathEffect = PathEffect.dashPathEffect(floatArrayOf(5.dp.toPx(), 4.dp.toPx()))) }
        pts.getOrNull(values.indexOfFirst { it.date.dayOfMonth == day })?.let { o -> drawLine(p.ink.copy(alpha = 0.4f), Offset(o.x, 0f), Offset(o.x, bottom), 1.dp.toPx()); drawCircle(p.ink, 5.dp.toPx(), o) }
    }
}

/** A test's history with its lab range as a green band, drawn only when the range is near the values. */
@Composable
fun HistoryChart(s: TestSeries) {
    val text = rememberTextMeasurer(); val p = look; val style = TextStyle(color = p.dim, fontSize = 11.sp)
    val v = s.results.map { it.value }; val r = s.latest
    val least = v.min(); val most = v.max()
    val span = (most - least).takeIf { it > 0 } ?: maxOf(abs(most) * 0.2, 1.0)
    val near = listOfNotNull(r.low, r.high).filter { it >= least - 2 * span && it <= most + 2 * span }
    val low = minOf(least, near.minOrNull() ?: least) - span * 0.2; val high = maxOf(most, near.maxOrNull() ?: most) + span * 0.2
    Canvas(Modifier.padding(top = 12.dp).fillMaxWidth().height(190.dp)) {
        val left = 38.dp.toPx(); val bottom = size.height - 18.dp.toPx(); val first = s.results.first().date.toEpochDay(); val days = (s.results.last().date.toEpochDay() - first).coerceAtLeast(1)
        val y = { x: Double -> (bottom - (bottom - 6.dp.toPx()) * ((x - low) / (high - low))).toFloat() }
        val bandTop = minOf(r.high ?: high, high); val bandLow = maxOf(r.low ?: low, low)
        if ((r.low != null || r.high != null) && bandTop > bandLow) drawRect(p.band.copy(alpha = 0.35f), Offset(left, y(bandTop)), Size(size.width - left, y(bandLow) - y(bandTop)))
        axis(text, style, p.line, low, high, left, bottom)
        val pad = 10.dp.toPx()
        val same = s.results.last().date.toEpochDay() == first
        val pts = s.results.mapIndexed { i, x -> Offset(left + pad + (size.width - left - 2 * pad) * (if (same) i / (s.results.size - 1f).coerceAtLeast(1f) else (x.date.toEpochDay() - first) / days.toFloat()), y(x.value)) }
        drawPath(Path().apply { pts.forEachIndexed { i, o -> if (i == 0) moveTo(o.x, o.y) else lineTo(o.x, o.y) } }, p.accent, style = Stroke(2.5.dp.toPx()))
        pts.forEachIndexed { i, o -> drawCircle(if (s.results[i].level().let { it == Level.LOW || it == Level.HIGH }) p.ringFar else p.ringGood, 5.dp.toPx(), o) }
        val a = text.measure(shownShort(s.results.first().date), style); drawText(a, topLeft = Offset(left, bottom + 3.dp.toPx()))
        if (!same) text.measure(shownShort(s.results.last().date), style).let { drawText(it, topLeft = Offset(size.width - it.size.width, bottom + 3.dp.toPx())) }
    }
}
