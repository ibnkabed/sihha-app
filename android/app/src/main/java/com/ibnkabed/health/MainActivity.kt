package com.ibnkabed.health

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        Lang.arabic = resources.configuration.locales[0].language == "ar"
        val store = Store(this)
        val wellness = Wellness(this)
        val source = healthSource(applicationContext)
        setContent { HealthTheme { App(store, wellness, source) } }
    }
}

enum class Tab { TODAY, DATA, RESULTS, MEDS, MORE }
enum class Part { OUTSIDE, ALL, NEXT }
enum class Page { SUMMARY, PROFILE, GOALS, ABOUT }

/** Where the app stands: any page can send the user to another one. */
class Way {
    var tab by mutableStateOf(Tab.TODAY)
    var metric by mutableStateOf(Metric.STEPS)
    var part by mutableStateOf(Part.OUTSIDE)
    var page by mutableStateOf<Page?>(null)
    var test by mutableStateOf<String?>(null)
    var adding by mutableStateOf<String?>(null)      // "" = a new test, a name = one more value of that test

    fun go(t: Tab) { tab = t; page = null; test = null }
    val deep get() = test != null || (tab == Tab.MORE && page != null)
    fun back() { if (test != null) test = null else page = null }
}

@Composable
fun App(store: Store, wellness: Wellness, source: HealthSource?) {
    val way = remember { Way() }
    BackHandler(way.deep || way.tab != Tab.TODAY) { if (way.deep) way.back() else way.go(Tab.TODAY) }
    Scaffold(containerColor = look.page, bottomBar = {
        Column {
            HorizontalDivider(color = look.line)
            NavigationBar(containerColor = look.card, tonalElevation = 0.dp) {
                listOf(
                    Triple(Tab.TODAY, Icons.Filled.Favorite, tr("Today", "اليوم")), Triple(Tab.DATA, Icons.Filled.Insights, tr("Data", "البيانات")),
                    Triple(Tab.RESULTS, Icons.Filled.Science, tr("Results", "التحاليل")), Triple(Tab.MEDS, Icons.Filled.Medication, tr("Meds", "الأدوية")),
                    Triple(Tab.MORE, Icons.Filled.MoreHoriz, tr("More", "المزيد")),
                ).forEach { (t, icon, label) ->
                    NavigationBarItem(way.tab == t, { way.go(t) }, { Icon(icon, null) }, Modifier.testTag("tab-${t.name}"), label = { Text(label, maxLines = 1) },
                        colors = NavigationBarItemDefaults.colors(look.accent, look.accent, look.inner, look.dim, look.dim))
                }
            }
        }
    }) { pad ->
        val test = way.test?.let { store.seriesOf(it) }
        Box(Modifier.padding(pad).fillMaxSize()) {
            when {
                test != null -> TestPage(test, store, way)
                way.tab == Tab.TODAY -> TodayPage(store, wellness, way)
                way.tab == Tab.DATA -> DataPage(wellness, source, way)
                way.tab == Tab.RESULTS -> ResultsPage(store, wellness, way)
                way.tab == Tab.MEDS -> MedsPage(store)
                way.page == Page.SUMMARY -> SummaryPage(store, wellness, way)
                way.page == Page.PROFILE -> ProfilePage(wellness, way)
                way.page == Page.GOALS -> GoalsPage(wellness, way)
                way.page == Page.ABOUT -> AboutPage(store, wellness, way)
                else -> MorePage(way)
            }
        }
    }
    way.adding?.let { name -> AddResultDialog(store, name) { way.adding = null } }
}

/** A page: its title, an action beside it, and what scrolls under them. */
@Composable
fun PageOf(title: String, back: (() -> Unit)? = null, action: @Composable () -> Unit = {}, content: @Composable ColumnScope.() -> Unit) = Column(Modifier.fillMaxSize()) {
    Row(Modifier.fillMaxWidth().background(look.page).heightIn(min = 60.dp).padding(start = if (back == null) 18.dp else 4.dp, end = 8.dp), verticalAlignment = Alignment.CenterVertically) {
        if (back != null) IconButton(back) { Icon(Icons.AutoMirrored.Filled.ArrowBack, tr("Back", "رجوع")) }
        Text(title, Modifier.weight(1f), fontSize = if (back == null) 26.sp else 20.sp, fontWeight = FontWeight.Bold, maxLines = 1)
        action()
    }
    Column(Modifier.fillMaxSize().imePadding().verticalScroll(rememberScrollState()).padding(horizontal = 16.dp).padding(bottom = 20.dp), Arrangement.spacedBy(10.dp), content = content)
}

@Composable
fun AddButton(name: String, click: () -> Unit) = FilledIconButton(click, colors = IconButtonDefaults.filledIconButtonColors(look.accent, look.onAccent)) { Icon(Icons.Filled.Add, name) }

// ---- Today

@Composable
fun TodayPage(store: Store, wellness: Wellness, way: Way) = PageOf(tr("Sihha", "صحة")) {
    val series = store.series()
    val outside = series.filter { it.outside }
    val cache = wellness.cache.value
    val shown = Metric.entries.filter { weekMeans(cache[it].orEmpty()).first != null }
    Heading(tr("Your week", "أسبوعك"), tr("the last 7 days", "آخر 7 أيام"))
    if (shown.isEmpty()) EmptyCard(Icons.Filled.Watch, tr("Your watch data goes here", "هنا بيانات ساعتك"),
        tr("Steps, sleep, heart rate and more, from HUAWEI Health or a file.", "الخطوات والنوم والنبض وغيرها، من HUAWEI Health أو من ملف."), tr("Bring my data", "اجلب بياناتي")) { way.go(Tab.DATA) }
    else {
        shown.chunked(2).forEach { two ->
            Row(Modifier.height(IntrinsicSize.Max), Arrangement.spacedBy(8.dp)) {
                two.forEach { m -> Gauge(m, cache[m].orEmpty(), wellness.goals.value.of(m), Modifier.weight(1f).fillMaxHeight()) { way.metric = m; way.go(Tab.DATA) } }
                if (two.size == 1) Spacer(Modifier.weight(1f))
            }
        }
        changeFromUsual(cache)?.let {
            Column(Modifier.fillMaxWidth().background(look.inner, androidx.compose.foundation.shape.RoundedCornerShape(14.dp)).padding(13.dp)) {
                Text(it, fontWeight = FontWeight.SemiBold, fontSize = 15.sp); Small(tr("From your own data. It is not a diagnosis.", "من بياناتك أنت، وليس تشخيصًا."))
            }
        }
    }
    if (outside.isNotEmpty()) {
        Heading(tr("Outside your lab's range", "خارج مدى مختبرك"), testsWord(outside.size))
        outside.take(3).forEach { s -> SeriesCard(s) { way.test = s.name } }
    }
    Heading(tr("Quick look", "نظرة سريعة"))
    val due = wellness.upcoming.filter { !it.done }.minByOrNull { it.due }
    val taking = store.meds.filter { it.active }
    Rows {
        RowLine(Icons.Filled.Science, tr("Results", "التحاليل"), if (series.isEmpty()) tr("Add the values from your last lab report", "أضف قيم آخر تقرير")
            else testsWord(series.size) + if (outside.isEmpty()) (if (series.size == 1) tr(", in range", "، ضمن المدى") else tr(", all in range", "، كلها ضمن المدى")) else tr(", ${outside.size} outside the range", "، منها ${outside.size} خارج المدى"), true) { way.part = Part.ALL; way.go(Tab.RESULTS) }
        RowLine(Icons.Filled.Event, tr("Coming up", "القادم"), due?.let { "${it.title} · ${daysAway(it.due)}" } ?: tr("No test or visit planned", "لا فحص ولا زيارة مخططة")) { way.part = Part.NEXT; way.go(Tab.RESULTS) }
        RowLine(Icons.Filled.Medication, tr("Taking now", "أتناوله الآن"), if (taking.isEmpty()) tr("Nothing yet", "لا شيء بعد") else taking.joinToString(tr(", ", "، ")) { it.name }) { way.go(Tab.MEDS) }
        RowLine(Icons.Filled.Description, tr("Summary for your doctor", "ملخص لطبيبك"), tr("Ready to show or share", "جاهز للعرض أو المشاركة")) { way.go(Tab.MORE); way.page = Page.SUMMARY }
    }
}

/** A ring for the week: how near the goal, or how near the user's own usual. */
@Composable
fun Gauge(m: Metric, values: List<DayValue>, goal: Double?, modifier: Modifier, click: () -> Unit) {
    val now = weekMeans(values).first ?: 0.0
    val base = usual(values)
    val text = m.format(now)
    Panel(modifier, 9.dp, click) {
        Row(Modifier.fillMaxHeight(), Arrangement.spacedBy(9.dp), Alignment.CenterVertically) {
            Box(Modifier.size(62.dp), Alignment.Center) {
                Ring(goal?.let { now / it } ?: 1.0, tone(now, goal, base).color, 5.dp, Modifier.fillMaxSize())
                Text(text, fontSize = if (text.length > 4) 13.sp else 16.sp, fontWeight = FontWeight.Bold, maxLines = 1)
            }
            Column {
                Text(m.label, fontSize = 13.sp, lineHeight = 17.sp, fontWeight = FontWeight.SemiBold, maxLines = 2)
                val tiny = @Composable { t: String -> Text(t, color = look.dim, fontSize = 11.sp, lineHeight = 15.sp) }
                tiny(if (m.addsUp) tr("${m.unit} a day", "${m.arUnit} يوميًا") else m.unitText)
                if (goal != null) tiny(tr("goal ", "الهدف ") + m.format(goal)) else if (base != null) tiny(tr("usual ", "المعتاد ") + m.format(base))
            }
        }
    }
}
