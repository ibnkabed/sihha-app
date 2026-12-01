import XCTest

/// Walks every screen of the app in the simulator and uses each feature: lab results and their chart, Apple Health
/// sync (the simulator's Health store), medications, the doctor-visit summary, the coming-up list, the medical
/// profile, export, and deleting everything. Each step is kept as a screenshot in the result bundle
/// (.github/workflows/simulator-test.yml exports them). The tests run in name order and share the app's data.
final class SihhaUITests: XCTestCase {
    let app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ lang: String) {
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

    func test1_English() {
        launch("en")
        XCTAssertTrue(app.navigationBars["At a glance"].waitForExistence(timeout: 15))
        shot("en-01-home-empty")

        // Results: two readings of one test make a series with a chart and a low flag
        tab("Results")
        shot("en-02-results-empty")
        addResult("Vitamin D", "18")
        XCTAssertTrue(app.staticTexts["Vitamin D"].waitForExistence(timeout: 5), "the result is listed")
        app.staticTexts["Vitamin D"].tap()
        addResult(nil, "35")
        sleep(1)
        shot("en-03-test-chart")
        back()
        shot("en-04-results-series")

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
        let sw = app.switches.firstMatch
        sw.tap(); sw.tap()
        shot("en-10-meds")

        // More: the doctor-visit summary, coming up, the profile, about and export
        tab("More")
        shot("en-11-more")
        app.buttons["Reports and doctor visit"].tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'Vitamin D'")).firstMatch.waitForExistence(timeout: 5),
                      "the summary names the test")
        shot("en-12-visit")
        back()
        app.buttons["Coming up: tests and follow-ups"].tap()
        app.navigationBars.buttons["Plan a test or visit"].tap()
        type("What (e.g. Vitamin D re-test)", "Vitamin D re-test")
        app.navigationBars.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts["Vitamin D re-test"].waitForExistence(timeout: 5), "the plan is listed")
        shot("en-13-coming-up")
        back()
        app.buttons["Medical profile"].tap()
        type("Blood type", "O+")
        app.buttons["Save"].tap()
        XCTAssertTrue(app.buttons["Saved"].waitForExistence(timeout: 5))
        shot("en-14-profile")
        back()
        app.buttons["About and data"].tap()
        XCTAssertTrue(app.links["Source code on GitHub"].exists || app.buttons["Source code on GitHub"].exists, "source link")
        shot("en-15-about")
        app.buttons["Export data"].tap()
        sleep(3)
        shot("en-16-export-sheet")
        let close = app.buttons["Close"]
        if close.waitForExistence(timeout: 5) { close.tap() } else { app.swipeDown(velocity: .fast) }
        sleep(1)

        tab("Home")
        shot("en-17-home-filled")
    }

    func test2_Arabic() {
        launch("ar")
        XCTAssertTrue(app.navigationBars["نظرة سريعة"].waitForExistence(timeout: 15))
        shot("ar-01-home")
        tab("التحاليل"); shot("ar-02-results")
        XCTAssertTrue(app.staticTexts["Vitamin D"].exists, "data kept between launches")
        tab("البيانات"); shot("ar-03-data")
        tab("الأدوية"); shot("ar-04-meds")
        tab("المزيد"); shot("ar-05-more")
        app.buttons["التقارير وزيارة الطبيب"].tap(); shot("ar-06-visit"); back()
        app.buttons["القادم: الفحوصات والمتابعات"].tap(); shot("ar-07-coming-up"); back()
        app.buttons["الملف الطبي"].tap(); shot("ar-08-profile"); back()
        app.buttons["عن التطبيق والبيانات"].tap(); shot("ar-09-about")
    }

    func test3_DeleteAll() {
        launch("en")
        tab("More")
        app.buttons["About and data"].tap()
        app.buttons["Delete all data"].tap()
        shot("en-18-delete-confirm")
        app.buttons.matching(identifier: "Delete").firstMatch.tap()
        tab("Results")
        XCTAssertFalse(app.staticTexts["Vitamin D"].exists, "results deleted")
        tab("Meds")
        XCTAssertFalse(app.staticTexts["Vitamin D3 50000 IU"].exists, "medications deleted")
        shot("en-19-after-delete")
    }
}
