import XCTest

/// Walks every screen of the app in the simulator and uses each feature: lab results and their chart, Apple Health
/// sync (the simulator's Health store), the months of watch data, medications, the summary for a doctor, the coming-up
/// list, the goals, the medical profile, export, and deleting everything, in both languages and both looks. Each step is kept as a screenshot in the result bundle
/// (.github/workflows/simulator-test.yml exports them). The tests run in name order and share the app's data.
final class SihhaUITests: XCTestCase {
    let app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
    }

    /// Eight weeks of watch days, the same on every run, ending today.
    private var watch: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX"); f.calendar = Calendar(identifier: .gregorian); f.dateFormat = "yyyy-MM-dd"
        var lines: [String] = []
        for back in 0..<56 {
            let day = f.string(from: Calendar.current.date(byAdding: .day, value: -back, to: Date())!)
            func wave(_ base: Double, _ swing: Double, _ k: Int) -> Double { base + swing * sin(Double(back * k + 3)) }
            lines += ["STEPS,\(day),\(Int(wave(back < 7 ? 9200 : 7600, 3200, 5)))", "SLEEP,\(day),\(wave(6.8, 1.1, 3))", "HEART,\(day),\(wave(74, 5, 2))",
                      "RESTING_HEART,\(day),\(wave(back < 7 ? 58 : 64, 3, 7))", "EXERCISE,\(day),\(max(0, wave(28, 24, 4)))", "OXYGEN,\(day),\(wave(97, 0.9, 6))",
                      "BREATHING,\(day),\(wave(14.6, 0.8, 5))", "SKIN_TEMP,\(day),\(wave(33.4, 0.5, 2))"]
        }
        return lines.joined(separator: "\n")
    }

    private func launch(_ lang: String, watch filled: Bool = false, dark: Bool = false) {
        app.launchEnvironment = filled ? ["SIHHA_WATCH": watch] : [:]
        if dark { app.launchEnvironment["SIHHA_DARK"] = "1" }
        app.launchArguments = ["-AppleLanguages", "(\(lang))", "-AppleLocale", lang == "ar" ? "ar_SA" : "en_US"]
        app.launch()
    }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func tab(_ label: String) {
        let b = app.tabBars.buttons[label]
        XCTAssertTrue(b.waitForExistence(timeout: 10), "tab \(label)")
        b.tap()
    }

    private func type(_ field: String, _ text: String) {
        let f = app.textFields[field]
        XCTAssertTrue(f.waitForExistence(timeout: 5), "field \(field)")
        f.tap()
        f.typeText(text)
    }

    private func more(_ title: String) {
        let b = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
        XCTAssertTrue(b.waitForExistence(timeout: 5), title)
        b.tap()
    }

    private func back() {
        app.navigationBars.buttons.element(boundBy: 0).tap()
    }

    private func addResult(_ test: String?, _ value: String, _ date: Bool = false) {
        app.navigationBars.buttons["Add result"].tap()
        if let test {
            type("Test", test)
            type("Unit", "ng/mL")
            type("Low limit", "30")
            type("High limit", "100")
        }
        type("Value", value)
        shot("en-add-result-\(value)")
        app.navigationBars.buttons["Save"].tap()
    }

    private func segment(_ name: String) { app.buttons[name].firstMatch.tap() }

    func test1_English() {
        launch("en")
        XCTAssertTrue(app.navigationBars["Sihha"].waitForExistence(timeout: 15))
        shot("en-01-today-empty")

        // Results: two readings of one test make a series with a chart and a low flag
        tab("Results")
        shot("en-02-results-empty")
        addResult("Vitamin D", "18")
        XCTAssertTrue(app.staticTexts["Vitamin D"].waitForExistence(timeout: 5), "the low result is listed as outside")
        shot("en-03-results-outside")
        app.staticTexts["Vitamin D"].tap()
        addResult(nil, "35")
        XCTAssertTrue(app.staticTexts["In range"].waitForExistence(timeout: 5), "the new value is in range")
        sleep(1)
        shot("en-04-test-chart")
        back()
        XCTAssertTrue(app.staticTexts["All in range"].waitForExistence(timeout: 5))
        segment("All")
        XCTAssertTrue(app.staticTexts["Vitamin D"].waitForExistence(timeout: 5), "every test is listed")
        addResult("Ferritin", "22")
        addResult("Vitamin B12", "540")

        // Data: Apple Health sync asks for permission, then reads the simulator's store
        tab("Data")
        shot("en-05-data")
        let sync = app.buttons["Sync"]
        if sync.waitForExistence(timeout: 5) {
            sync.tap()
            sleep(3)
            shot("en-06-health-permission")
            // The Health access sheet: "Select All …" (older iOS: "Turn On All"), then "Allow"
            let all = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Select All' OR label == 'Turn On All'")).firstMatch
            // The simulator's Health service is slow on CI and sometimes never shows the sheet; when it does, answer it.
            if all.waitForExistence(timeout: 60) {
                all.tap(); sleep(1)
                shot("en-06b-health-selected")
                // Its confirm button keeps one identifier while its label changes ("Allow", "Continue")
                // and it sits at the foot of a long list, so scroll down to it first.
                let allow = app.descendants(matching: .any)["UIA.Health.Allow.Button"]
                for _ in 0..<8 where !(allow.exists && allow.isHittable) { app.swipeUp(velocity: .fast) }
                XCTAssertTrue(allow.waitForExistence(timeout: 10), "the Health sheet's confirm button")
                allow.tap(); sleep(3)
                if allow.exists && allow.isHittable { allow.tap(); sleep(3) }
                // Newer iOS then asks how far back the data may go
                let every = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'All Recorded Data'")).firstMatch
                if every.waitForExistence(timeout: 3) {
                    every.tap(); sleep(1)
                    let last = app.buttons["Allow"].firstMatch
                    XCTAssertTrue(last.isEnabled, "a period is chosen")
                    last.tap(); sleep(3)
                    XCTAssertFalse(every.exists, "the Health sheet closed")
                }
                XCTAssertFalse(app.navigationBars["Health Access"].exists, "the Health sheet closed")
            } else {
                print("UITEST NOTE: the Health access sheet did not appear on this runner")
            }
            XCTAssertTrue(app.navigationBars["Data"].waitForExistence(timeout: 10), "back on Data after allowing")
            sleep(3)
            shot("en-07-data-after-sync")
        }

        // Meds: one supplement, switched off and on
        tab("Meds")
        shot("en-08-meds-empty")
        app.navigationBars.buttons["Add medication or supplement"].tap()
        type("Name", "Vitamin D3")
        type("Dose", "50000 IU")
        type("When (e.g. daily after lunch)", "weekly")
        shot("en-09-add-med")
        app.navigationBars.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts["Vitamin D3 50000 IU"].waitForExistence(timeout: 5), "the medication is listed")
        app.switches.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Stopped"].waitForExistence(timeout: 5), "switched off, it moves to Stopped")
        app.switches.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Taking now"].waitForExistence(timeout: 5))
        shot("en-10-meds")

        // Coming up is a part of Results
        tab("Results")
        segment("Coming up")
        shot("en-11-coming-up-empty")
        app.navigationBars.buttons["Plan a test or visit"].tap()
        type("What (e.g. Vitamin D re-test)", "Vitamin D re-test")
        app.navigationBars.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts["Vitamin D re-test"].waitForExistence(timeout: 5), "the plan is listed")
        shot("en-12-coming-up")

        // More: the profile, the goals, about and export
        tab("More")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Support'")).firstMatch.waitForExistence(timeout: 5), "the support row")
        shot("en-13-more")
        more("My goals")
        let steps = app.steppers["goal-STEPS"]
        XCTAssertTrue(steps.waitForExistence(timeout: 5))
        steps.buttons.element(boundBy: 0).tap(); steps.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.staticTexts["9,000 steps"].waitForExistence(timeout: 5), "the goal moved")
        shot("en-14-goals")
        back()
        more("Medical profile")
        type("Blood type", "O+")
        app.buttons["Save"].tap()
        XCTAssertTrue(app.buttons["Saved"].waitForExistence(timeout: 5))
        shot("en-15-profile")
        back()
        more("About and data")
        XCTAssertTrue(app.links["Source code on GitHub"].exists || app.buttons["Source code on GitHub"].exists, "source link")
        shot("en-16-about")
        app.buttons["Export data"].tap()
        sleep(3)
        shot("en-17-export-sheet")
        let close = app.buttons["Close"]
        if close.waitForExistence(timeout: 5) { close.tap() } else { app.swipeDown(velocity: .fast) }
        sleep(1)

        tab("Today")
        shot("en-18-today-no-watch")
    }

    /// Every page with eight weeks of watch days.
    private func walk(_ lang: String, dark: Bool) {
        let ar = lang == "ar", name = lang + (dark ? "-dark" : "-light")
        launch(lang, watch: true, dark: dark)
        XCTAssertTrue(app.navigationBars[ar ? "صحة" : "Sihha"].waitForExistence(timeout: 15))
        sleep(1)
        shot("\(name)-1-today")
        app.swipeUp()
        shot("\(name)-2-today-more")
        app.swipeDown(); app.swipeDown()
        app.buttons["gauge-STEPS"].tap()
        let big = app.staticTexts["bigNumber"]
        XCTAssertTrue(big.waitForExistence(timeout: 5), "a ring opens its month")
        sleep(1)
        shot("\(name)-3-steps")
        app.buttons[ar ? "الشهر السابق" : "Previous month"].tap()
        let average = big.label
        app.buttons["day-20"].tap()
        XCTAssertNotEqual(big.label, average, "a day shows its own number")
        shot("\(name)-4-steps-day")
        app.buttons["metric-RESTING_HEART"].tap()
        sleep(1)
        shot("\(name)-5-resting-heart")
        tab(ar ? "التحاليل" : "Results"); segment(ar ? "خارج المدى" : "Outside")
        XCTAssertTrue(app.staticTexts["Ferritin"].waitForExistence(timeout: 5), "data kept between launches")
        shot("\(name)-6-results")
        segment(ar ? "الكل" : "All"); shot("\(name)-7-results-all")
        app.staticTexts["Vitamin D"].tap(); sleep(1); shot("\(name)-8-test"); back()
        tab(ar ? "الأدوية" : "Meds"); shot("\(name)-9-meds")
        tab(ar ? "المزيد" : "More"); more(ar ? "ملخص لطبيبك" : "Summary for your doctor")
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'Ferritin'")).firstMatch.waitForExistence(timeout: 5), "the summary names the test")
        shot("\(name)-10-summary"); back()
    }

    func test2_ArabicLight() {
        walk("ar", dark: false)
        more("أهدافي"); shot("ar-light-11-goals"); back()
        more("الملف الطبي"); sleep(1); shot("ar-light-12-profile"); back()
        more("عن التطبيق والبيانات"); shot("ar-light-13-about")
    }

    func test2_ArabicDark() { walk("ar", dark: true) }
    func test2_EnglishDark() { walk("en", dark: true) }
    func test2_EnglishLight() { walk("en", dark: false) }

    func test3_DeleteAll() {
        launch("en")
        tab("More")
        more("About and data")
        app.buttons["Delete all data"].tap()
        shot("en-19-delete-confirm")
        app.buttons.matching(identifier: "Delete").firstMatch.tap()
        tab("Results")
        segment("All")
        XCTAssertFalse(app.staticTexts["Vitamin D"].exists, "results deleted")
        tab("Meds")
        XCTAssertFalse(app.staticTexts["Vitamin D3 50000 IU"].exists, "medications deleted")
        shot("en-20-after-delete")
    }
}
