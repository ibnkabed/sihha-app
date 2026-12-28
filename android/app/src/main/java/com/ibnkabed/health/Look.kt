package com.ibnkabed.health

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/** Sihha's own colours, light and dark. */
data class Palette(
    val page: Color, val card: Color, val inner: Color, val line: Color, val ink: Color, val dim: Color, val accent: Color, val onAccent: Color,
    val track: Color, val band: Color, val good: Color, val warn: Color, val bad: Color, val ringGood: Color, val ringNear: Color, val ringFar: Color,
)

private val Light = Palette(Color(0xFFF2F7F5), Color(0xFFFFFFFF), Color(0xFFEAF2EF), Color(0xFFD9E6E1), Color(0xFF10211C), Color(0xFF566B64), Color(0xFF0E8A63), Color.White,
    Color(0xFFDFE9E5), Color(0xFFA9D48A), Color(0xFF3F7A12), Color(0xFF8A5B00), Color(0xFFC23B39), Color(0xFF5E9A1E), Color(0xFFD99A00), Color(0xFFD64545))
private val Dark = Palette(Color(0xFF06120F), Color(0xFF0E1D1A), Color(0xFF152723), Color(0xFF1F3631), Color(0xFFF1FBF8), Color(0xFFA3B8B2), Color(0xFF34D399), Color(0xFF03211C),
    Color(0xFF22332F), Color(0xFF3F6A1C), Color(0xFF9CCC55), Color(0xFFF2C94C), Color(0xFFFF8F8D), Color(0xFF639922), Color(0xFFF2C94C), Color(0xFFE24B4A))

val LocalLook = staticCompositionLocalOf { Light }
val look: Palette @Composable @ReadOnlyComposable get() = LocalLook.current

@Composable
fun HealthTheme(content: @Composable () -> Unit) {
    val dark = isSystemInDarkTheme()
    val p = if (dark) Dark else Light
    val base = if (dark) darkColorScheme() else lightColorScheme()
    val scheme = base.copy(
        primary = p.accent, onPrimary = p.onAccent, primaryContainer = p.inner, onPrimaryContainer = p.ink, secondary = p.accent, secondaryContainer = p.inner, onSecondaryContainer = p.accent,
        background = p.page, onBackground = p.ink, surface = p.page, onSurface = p.ink, surfaceVariant = p.inner, onSurfaceVariant = p.dim, outline = p.dim, outlineVariant = p.line,
        surfaceContainerLowest = p.card, surfaceContainerLow = p.card, surfaceContainer = p.card, surfaceContainerHigh = p.card, surfaceContainerHighest = p.card, error = p.bad, surfaceTint = p.card,
    )
    CompositionLocalProvider(LocalLook provides p) { MaterialTheme(colorScheme = scheme) { Surface(color = p.page, contentColor = p.ink, content = content) } }
}

val Tone.color: Color @Composable get() = when (this) { Tone.GOOD -> look.ringGood; Tone.NEAR -> look.ringNear; Tone.FAR -> look.ringFar; Tone.PLAIN -> look.accent }

@Composable
fun levelColor(l: Level) = when (l) { Level.LOW, Level.HIGH -> look.bad; Level.NORMAL -> look.good; Level.UNKNOWN -> look.dim }

fun levelText(l: Level) = when (l) {
    Level.LOW -> tr("Low", "منخفض"); Level.HIGH -> tr("High", "مرتفع"); Level.NORMAL -> tr("In range", "ضمن المدى"); Level.UNKNOWN -> tr("No range", "بلا مدى")
}

fun Metric.icon(): ImageVector = when (this) {
    Metric.STEPS -> Icons.Filled.DirectionsWalk; Metric.SLEEP -> Icons.Filled.Bedtime; Metric.HEART -> Icons.Filled.Favorite
    Metric.RESTING_HEART -> Icons.Filled.MonitorHeart; Metric.EXERCISE -> Icons.Filled.FitnessCenter; Metric.STRESS -> Icons.Filled.Psychology
    Metric.OXYGEN -> Icons.Filled.Air; Metric.BREATHING -> Icons.Filled.Waves; Metric.SKIN_TEMP -> Icons.Filled.Thermostat
}

private val round = RoundedCornerShape(18.dp)

/** Sihha's card: flat, with a thin line around it. */
@Composable
fun Panel(modifier: Modifier = Modifier, padding: Dp = 14.dp, click: (() -> Unit)? = null, content: @Composable ColumnScope.() -> Unit) =
    Column(modifier.fillMaxWidth().clip(round).background(look.card).border(1.dp, look.line, round).let { if (click != null) it.clickable(role = Role.Button, onClick = click) else it }.padding(padding), content = content)

@Composable
fun Small(text: String, modifier: Modifier = Modifier, color: Color = look.dim) = Text(text, modifier, color = color, fontSize = 13.sp, lineHeight = 19.sp)

@Composable
fun Pill(text: String, color: Color = look.dim) =
    Text(text, Modifier.background(color.copy(alpha = 0.14f), RoundedCornerShape(8.dp)).padding(horizontal = 9.dp, vertical = 3.dp), color = color, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, maxLines = 1)

@Composable
fun LevelPill(l: Level) = Pill((if (l == Level.HIGH) "↑ " else if (l == Level.LOW) "↓ " else "") + levelText(l), levelColor(l))

@Composable
fun RoundIcon(icon: ImageVector, color: Color = look.accent, size: Dp = 38.dp) =
    Box(Modifier.size(size).background(color.copy(alpha = 0.14f), CircleShape), Alignment.Center) { Icon(icon, null, Modifier.size(size * 0.53f), tint = color) }

@Composable
fun Ring(share: Double, color: Color, width: Dp, modifier: Modifier) {
    val track = look.track
    Canvas(modifier) {
        val w = width.toPx(); val box = Size(size.width - w, size.height - w); val at = Offset(w / 2, w / 2)
        drawArc(track, 0f, 360f, false, at, box, style = Stroke(w))
        if (share > 0) drawArc(color, -90f, 360f * share.coerceAtMost(1.0).toFloat(), false, at, box, style = Stroke(w, cap = StrokeCap.Round))
    }
}

/** Where a value sits against the lab's own range: the range in green, the value as a dot. Low is always on the left. */
@Composable
fun RangeBar(r: LabResult) {
    val s = rangeScale(r) ?: return
    val track = look.track; val band = look.band; val edge = look.card; val dot = if (r.level() == Level.NORMAL) look.ringGood else look.ringFar
    Canvas(Modifier.fillMaxWidth().height(18.dp)) {
        val h = 8.dp.toPx(); val top = (size.height - h) / 2; val corner = CornerRadius(h / 2)
        drawRoundRect(track, Offset(0f, top), Size(size.width, h), corner)
        drawRoundRect(band, Offset(size.width * s.from, top), Size((size.width * (s.to - s.from)).coerceAtLeast(h), h), corner)
        val c = Offset(size.width * s.dot, size.height / 2)
        drawCircle(edge, 9.dp.toPx(), c); drawCircle(dot, 6.5.dp.toPx(), c)
    }
}

@Composable
fun <T> Segments(items: List<Pair<T, String>>, chosen: T, choose: (T) -> Unit) =
    Row(Modifier.fillMaxWidth().background(look.card, RoundedCornerShape(14.dp)).border(1.dp, look.line, RoundedCornerShape(14.dp)).padding(3.dp), Arrangement.spacedBy(3.dp)) {
        items.forEach { (value, title) ->
            val on = value == chosen
            Box(Modifier.weight(1f).heightIn(min = 44.dp).clip(RoundedCornerShape(11.dp)).background(if (on) look.accent else Color.Transparent).clickable(role = Role.Tab) { choose(value) }.semantics { selected = on }, Alignment.Center) {
                Text(title, color = if (on) look.onAccent else look.dim, fontSize = 14.sp, fontWeight = if (on) FontWeight.SemiBold else FontWeight.Normal, maxLines = 1)
            }
        }
    }

@Composable
fun MainButton(text: String, modifier: Modifier = Modifier, quiet: Boolean = false, enabled: Boolean = true, click: () -> Unit) =
    Button(click, modifier.heightIn(min = 48.dp), enabled, RoundedCornerShape(14.dp), if (quiet) ButtonDefaults.buttonColors(look.inner, look.ink) else ButtonDefaults.buttonColors(look.accent, look.onAccent, look.accent.copy(alpha = 0.45f), look.onAccent),
        elevation = null, contentPadding = PaddingValues(horizontal = 14.dp)) { Text(text, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, textAlign = TextAlign.Center) }

/** A page with nothing in it yet: what it is for, and the first step. */
@Composable
fun EmptyCard(icon: ImageVector, title: String, text: String, button: String = "", click: () -> Unit = {}) = Panel(padding = 22.dp) {
    Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp), Alignment.CenterHorizontally) {
        RoundIcon(icon, size = 56.dp)
        Text(title, fontSize = 19.sp, fontWeight = FontWeight.Bold, textAlign = TextAlign.Center)
        Text(text, color = look.dim, fontSize = 14.sp, lineHeight = 21.sp, textAlign = TextAlign.Center)
        if (button.isNotEmpty()) MainButton(button, Modifier.fillMaxWidth().padding(top = 8.dp), click = click)
    }
}

/** Rows in one card, with a line between them. */
@Composable
fun Rows(content: @Composable ColumnScope.() -> Unit) = Column(Modifier.fillMaxWidth().clip(round).background(look.card).border(1.dp, look.line, round), content = content)

@Composable
fun RowLine(icon: ImageVector, title: String, text: String, first: Boolean = false, click: () -> Unit) {
    if (!first) HorizontalDivider(color = look.line)
    Row(Modifier.fillMaxWidth().clickable(role = Role.Button, onClick = click).padding(horizontal = 13.dp, vertical = 11.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
        RoundIcon(icon)
        Column(Modifier.weight(1f)) { Text(title, fontWeight = FontWeight.SemiBold); Small(text) }
        Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = look.dim)
    }
}

@Composable
fun Heading(title: String, small: String = "") = Row(Modifier.padding(top = 10.dp), Arrangement.spacedBy(8.dp), Alignment.Bottom) {
    Text(title, fontSize = 17.sp, fontWeight = FontWeight.Bold); if (small.isNotEmpty()) Small(small)
}

/** «⋯» with the one action a row can have beside its own. */
@Composable
fun DeleteMenu(delete: () -> Unit) {
    var open by remember { mutableStateOf(false) }
    Box {
        IconButton({ open = true }) { Icon(Icons.Filled.MoreVert, tr("More actions", "إجراءات"), tint = look.dim) }
        DropdownMenu(open, { open = false }) { DropdownMenuItem({ Text(tr("Delete", "حذف"), color = look.bad) }, { open = false; delete() }) }
    }
}

fun Modifier.faded(yes: Boolean) = if (yes) alpha(0.6f) else this
