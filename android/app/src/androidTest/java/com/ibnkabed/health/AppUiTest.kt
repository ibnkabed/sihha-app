package com.ibnkabed.health

import android.app.LocaleManager
import android.graphics.Bitmap
import android.os.LocaleList
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onFirst
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.test.performTextReplacement
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.FixMethodOrder
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.junit.runners.MethodSorters
import java.io.File

/**
 * Walks every screen of the app in the emulator and uses each feature (results and their chart, medications, the
 * doctor-visit summary, coming up, the medical profile), in English and then in Arabic, keeping a screenshot of each
 * step in the app's files folder (`.github/workflows/android.yml` pulls them). The tests run in name order.
 */
@RunWith(AndroidJUnit4::class)
@FixMethodOrder(MethodSorters.NAME_ASCENDING)
class AppUiTest {
    @get:Rule val rule = createAndroidComposeRule<MainActivity>()

    private fun shot(name: String) {
        rule.waitForIdle()
        Thread.sleep(600)
        val inst = InstrumentationRegistry.getInstrumentation()
        val bmp = inst.uiAutomation.takeScreenshot() ?: return
        val dir = File(inst.targetContext.getExternalFilesDir(null), "uitest").apply { mkdirs() }
        File(dir, "$name.png").outputStream().use { bmp.compress(Bitmap.CompressFormat.PNG, 100, it) }
    }

    /** Clicks the first clickable element showing exactly this text (a tab, a button, a list card). */
    private fun tap(text: String) {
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
        rule.activityRule.scenario.recreate()
        rule.waitForIdle()
    }

    @Test fun test1_English() {
        language("en")
        waitFor("At a glance"); shot("en-01-home-empty")

        tap("Results"); shot("en-02-results-empty")
        tap("Add result")
        field("Test", "Vitamin D"); field("Value", "18"); field("Unit", "ng/mL"); field("Low limit", "30"); field("High limit", "100")
        shot("en-03-add-result")
        tap("Save")
        waitFor("Vitamin D"); shot("en-04-results-one")
        tap("Vitamin D")
        rule.onNodeWithContentDescription("Add result").performClick()
        field("Value", "35"); tap("Save")
        waitFor("35"); shot("en-05-test-chart")
        pressBack()

        tap("Data"); shot("en-06-data")

        tap("Meds"); shot("en-07-meds-empty")
        tap("Add medication or supplement")
        field("Name", "Vitamin D3"); field("Dose", "50000 IU"); field("When", "weekly")
        shot("en-08-add-med"); tap("Save")
        waitFor("Vitamin D3"); shot("en-09-meds")

        tap("More"); shot("en-10-more")
        tap("Reports and doctor visit"); waitFor("For your next doctor visit"); shot("en-11-visit")
        pressBack()
        tap("Coming up: tests and follow-ups"); tap("Plan a test or visit")
        field("What", "Vitamin D re-test"); rule.onAllNodes(hasSetTextAction() and hasText("When (YYYY-MM-DD)", substring = true)).onFirst().performTextReplacement("2027-03-01"); tap("Save")
        rule.waitUntil(30_000) { rule.onAllNodes(hasText("Plan a test or visit") and hasClickAction()).fetchSemanticsNodes().isNotEmpty() && rule.onAllNodes(hasSetTextAction()).fetchSemanticsNodes().isEmpty() }
        waitFor("Vitamin D re-test"); shot("en-12-coming-up")
        pressBack()
        tap("Medical profile"); field("Blood type", "O+"); tap("Save"); waitFor("Saved"); shot("en-13-profile")
        pressBack()
        tap("About and data"); waitFor("Source code on GitHub"); shot("en-14-about")
        pressBack()
        tap("Home"); waitFor("Vitamin D3"); waitFor("Vitamin D re-test"); shot("en-15-home-filled")
    }

    @Test fun test2_Arabic() {
        language("ar")
        waitFor("نظرة سريعة"); shot("ar-01-home")
        tap("التحاليل"); waitFor("Vitamin D"); shot("ar-02-results")
        tap("البيانات"); shot("ar-03-data")
        tap("الأدوية"); shot("ar-04-meds")
        tap("المزيد"); shot("ar-05-more")
        tap("التقارير وزيارة الطبيب"); shot("ar-06-visit"); pressBack()
        tap("القادم: الفحوصات والمتابعات"); shot("ar-07-coming-up"); pressBack()
        tap("الملف الطبي"); shot("ar-08-profile"); pressBack()
        tap("عن التطبيق والبيانات"); shot("ar-09-about")
        language("en")
    }

    private fun pressBack() {
        rule.activityRule.scenario.onActivity { it.onBackPressedDispatcher.onBackPressed() }
        rule.waitForIdle()
    }
}
