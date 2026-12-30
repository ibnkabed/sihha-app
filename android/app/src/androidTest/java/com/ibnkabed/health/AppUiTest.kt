package com.ibnkabed.health

import android.app.LocaleManager
import android.graphics.Bitmap
import android.os.LocaleList
import android.view.accessibility.AccessibilityNodeInfo
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.createEmptyComposeRule
import androidx.compose.ui.test.onFirst
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import androidx.test.core.app.ActivityScenario
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.After
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.FixMethodOrder
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.junit.runners.MethodSorters
import java.io.File
import java.time.LocalDate
import kotlin.math.sin

/**
 * Walks every screen of the app in the emulator and uses each feature, in both languages and both looks, keeping a
 * screenshot of each step in the app's files folder (`.github/workflows/android.yml` pulls them). The tests run in name order.
 */
@RunWith(AndroidJUnit4::class)
@FixMethodOrder(MethodSorters.NAME_ASCENDING)
class AppUiTest {
    @get:Rule val rule = createEmptyComposeRule()
    private lateinit var scenario: ActivityScenario<MainActivity>

    @Before fun open() { scenario = ActivityScenario.launch(MainActivity::class.java) }
    @After fun close() = scenario.close()

    /** On a busy machine the emulator's home screen may stop answering, and Android puts its window over the app. */
    private fun putAwaySystemErrors() {
        val automation = InstrumentationRegistry.getInstrumentation().uiAutomation
        val end = System.currentTimeMillis() + 10_000
        while (System.currentTimeMillis() < end) {
            val button = automation.rootInActiveWindow?.let { root -> listOf("android:id/aerr_wait", "android:id/aerr_close").firstNotNullOfOrNull { root.findAccessibilityNodeInfosByViewId(it).firstOrNull() } } ?: return
            button.performAction(AccessibilityNodeInfo.ACTION_CLICK)
            Thread.sleep(500)
        }
        throw AssertionError("An Android error window stays over the app")
    }

    /** Clicks what has this tag or description. */
    private fun press(name: String) {
        putAwaySystemErrors()
        val m = hasTestTag(name) or (hasContentDescription(name) and hasClickAction())
        rule.waitUntil(30_000) { rule.onAllNodes(m).fetchSemanticsNodes().isNotEmpty() }
        val node = rule.onAllNodes(m).onFirst()
        runCatching { node.performScrollTo() }
        node.performClick()
        rule.waitForIdle()
    }

    /** Eight weeks of watch days, the same on every run, ending today. */
    private fun watch() = (0L until 56L).joinToString("\n") { back ->
        val day = LocalDate.now().minusDays(back)
        fun wave(base: Double, swing: Double, k: Int) = base + swing * sin((back * k + 3).toDouble())
        listOf("STEPS" to wave(if (back < 7) 9200.0 else 7600.0, 3200.0, 5), "SLEEP" to wave(6.8, 1.1, 3), "HEART" to wave(74.0, 5.0, 2), "RESTING_HEART" to wave(if (back < 7) 58.0 else 64.0, 3.0, 7),
            "EXERCISE" to maxOf(0.0, wave(28.0, 24.0, 4)), "OXYGEN" to wave(97.0, 0.9, 6), "BREATHING" to wave(14.6, 0.8, 5), "SKIN_TEMP" to wave(33.4, 0.5, 2)).joinToString("\n") { "${it.first},$day,${it.second}" }
    }

    private fun shot(name: String) {
        putAwaySystemErrors()
        rule.waitForIdle()
        Thread.sleep(600)
        val inst = InstrumentationRegistry.getInstrumentation()
        val bmp = inst.uiAutomation.takeScreenshot() ?: return
        val dir = File(inst.targetContext.getExternalFilesDir(null), "uitest").apply { mkdirs() }
        File(dir, "$name.png").outputStream().use { bmp.compress(Bitmap.CompressFormat.PNG, 100, it) }
    }

    /** Clicks the first clickable element showing exactly this text (a tab, a button, a list card). */
    private fun tap(text: String) {
        putAwaySystemErrors()
        rule.waitUntil(30_000) { rule.onAllNodes(hasText(text) and hasClickAction()).fetchSemanticsNodes().isNotEmpty() }
        val node = rule.onAllNodes(hasText(text) and hasClickAction()).onFirst()
        // The keyboard shrinks a form after typing, so a Save button below the fields can leave the screen:
        // bring it into view first (tabs have no scroll parent, hence runCatching).
        // The keyboard may still be sliding in, which moves the button under the click, so wait until it stands still.
        var last: Rect? = null
        for (i in 1..15) {
            runCatching { node.performScrollTo() }
            rule.waitForIdle()
            val now = node.fetchSemanticsNode().boundsInRoot
            if (now == last) break
            last = now
            Thread.sleep(400)
        }
        node.performClick()
        rule.waitForIdle()
    }

    private fun field(label: String, value: String) =
        rule.onAllNodes(hasSetTextAction() and hasText(label, substring = true)).onFirst().performTextInput(value)

    private fun waitFor(text: String) = rule.waitUntil(30_000) {
        rule.onAllNodes(hasText(text, substring = true)).fetchSemanticsNodes().isNotEmpty()
    }

    private fun language(tag: String) {
        val ctx = InstrumentationRegistry.getInstrumentation().targetContext
        ctx.getSystemService(LocaleManager::class.java).applicationLocales = LocaleList.forLanguageTags(tag)
        Thread.sleep(1500)
        scenario.recreate()
        rule.waitForIdle()
    }

    private fun dark(yes: Boolean) {
        InstrumentationRegistry.getInstrumentation().uiAutomation.executeShellCommand("cmd uimode night ${if (yes) "yes" else "no"}").close()
        Thread.sleep(1500)
        rule.waitForIdle()
    }

    @Test fun test1_English() {
        dark(false); language("en")
        waitFor("Your watch data goes here"); shot("en-01-today-empty")

        press("tab-RESULTS"); shot("en-02-results-empty")
        press("Add result")
        field("Test", "Vitamin D"); field("Value", "18"); field("Unit", "ng/mL"); field("Low limit", "30"); field("High limit", "100")
        shot("en-03-add-result")
        tap("Save")
        waitFor("Vitamin D"); shot("en-04-results-outside")
        tap("Vitamin D")
        press("Add result")
        field("Value", "٣٥"); tap("Save")                    // Arabic digits are read as numbers
        waitFor("In range"); shot("en-05-test-chart")
        pressBack()
        waitFor("All in range")
        tap("All")
        press("Add result")
        field("Test", "Ferritin"); field("Value", "22"); field("Unit", "ng/mL"); field("Low limit", "30"); field("High limit", "400"); tap("Save")
        waitFor("Ferritin")

        press("tab-DATA"); waitFor("Every day in one place"); shot("en-06-data-empty")

        press("tab-MEDS"); shot("en-07-meds-empty")
        press("Add medication or supplement")
        field("Name", "Vitamin D3"); field("Dose", "50000 IU"); field("When", "weekly")
        shot("en-08-add-med"); tap("Save")
        waitFor("Vitamin D3"); press("taking"); waitFor("Stopped"); press("taking"); waitFor("Taking now"); shot("en-09-meds")

        press("tab-RESULTS"); tap("Coming up"); shot("en-10-coming-up-empty")
        press("Plan a test or visit")
        field("What", "Vitamin D re-test"); press("date"); waitFor("Choose"); shot("en-11-date"); tap("Choose"); tap("Save")
        waitFor("Vitamin D re-test"); shot("en-12-coming-up")

        press("tab-MORE"); shot("en-13-more")
        waitFor("Report a problem or ask a question"); assertTrue(Support.url, Support.url.startsWith("https://ibnkabed-support.pages.dev/?app=sihha&v=${BuildConfig.VERSION_NAME}&os=android&lang=en"))
        tap("Medical profile"); field("Blood type", "O+"); tap("Save"); waitFor("Saved"); shot("en-14-profile")
        pressBack()
        tap("My goals"); press("less-STEPS"); press("less-STEPS"); waitFor("9,000 steps"); shot("en-15-goals")
        pressBack()
        tap("About and data"); waitFor("Source code on GitHub"); shot("en-16-about")
        pressBack()
    }

    /** Every page with eight weeks of watch days. */
    private fun walk(lang: String, night: Boolean) {
        val ar = lang == "ar"; val name = "$lang-" + if (night) "dark" else "light"
        dark(night); language(lang)
        Wellness(InstrumentationRegistry.getInstrumentation().targetContext).importText(watch())
        scenario.recreate()
        waitFor(if (ar) "أسبوعك" else "Your week"); shot("$name-1-today")
        rule.onAllNodes(hasText(if (ar) "ملخص لطبيبك" else "Summary for your doctor")).onFirst().performScrollTo(); shot("$name-2-today-more")
        tap(if (ar) "الخطوات" else "Steps"); shot("$name-3-steps")
        press(if (ar) "الشهر السابق" else "Previous month"); press("day-20"); shot("$name-4-steps-day")
        press("metric-RESTING_HEART"); shot("$name-5-resting-heart")
        press("tab-RESULTS"); waitFor("Ferritin"); shot("$name-6-results")
        tap(if (ar) "الكل" else "All"); shot("$name-7-results-all")
        tap("Vitamin D"); shot("$name-8-test"); pressBack()
        press("tab-MEDS"); shot("$name-9-meds")
        press("tab-MORE"); tap(if (ar) "ملخص لطبيبك" else "Summary for your doctor"); waitFor("Ferritin"); waitFor("O+"); shot("$name-10-summary"); pressBack()
    }

    @Test fun test2_ArabicLight() {
        walk("ar", false)
        tap("الملف الطبي"); shot("ar-light-11-profile"); pressBack()
        tap("أهدافي"); shot("ar-light-12-goals"); pressBack()
        tap("عن التطبيق والبيانات"); shot("ar-light-13-about")
    }

    @Test fun test3_EnglishLight() = walk("en", false)
    @Test fun test4_ArabicDark() = walk("ar", true)
    @Test fun test5_EnglishDark() = walk("en", true)

    @Test fun test6_DeleteAll() {
        dark(false); language("en")
        press("tab-MORE"); tap("About and data"); tap("Delete all data"); shot("en-17-delete"); tap("Delete")
        pressBack()
        press("tab-RESULTS"); waitFor("No results yet"); press("tab-DATA"); waitFor("Every day in one place"); press("tab-MEDS"); waitFor("Nothing here yet"); shot("en-18-after-delete")
    }

    private fun pressBack() {
        scenario.onActivity { it.onBackPressedDispatcher.onBackPressed() }
        rule.waitForIdle()
    }
}
