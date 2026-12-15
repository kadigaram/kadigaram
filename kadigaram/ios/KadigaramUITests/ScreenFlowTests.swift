import XCTest

/// The main things someone does in the app, each saved as screenshots you can look through on the run's
/// Summary page. The date is fixed (see ScreenTest.fixedDate) and the location search is answered without the
/// network, so every run shows the same screens.
final class ScreenFlowTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    /// Someone says no to location access, then picks a place by hand in Settings.
    @MainActor
    func testLocationDeniedThenManualEntry() throws {
        let app = XCUIApplication()
        app.resetAuthorizationStatus(for: .location)
        app.launchArguments = ["-UITestMode", "-UITestFixedDate", ScreenTest.fixedDate, "-UITestReset"]
        app.launch()

        XCTAssertNotNil(ScreenTest.answerSystemAlert(with: ScreenTest.deny), "The app didn't ask for location access")
        let beforeValue = ScreenTest.nazhigai(app)
        saveScreenshot("1 Dashboard after location is denied (Chennai default)")

        ScreenTest.openMenu(app, item: "Settings")
        let manual = app.switches["Use Manual Location"]
        XCTAssertTrue(manual.waitForExistence(timeout: 5))
        if manual.value as? String != "1" { manual.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap() }
        let location = ScreenTest.button(app, startingWith: "Location")
        XCTAssertTrue(location.waitForExistence(timeout: 5), "Settings has no Location button after turning on manual location")
        location.tap()

        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("Auckland")
        let auckland = ScreenTest.button(app, startingWith: "Auckland, Auckland, New Zealand")
        XCTAssertTrue(auckland.waitForExistence(timeout: 5), "The search didn't offer Auckland")
        saveScreenshot("2 Location search")
        auckland.tap()

        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Auckland'")).firstMatch.waitForExistence(timeout: 5),
                      "Settings doesn't show the chosen place")
        saveScreenshot("3 Settings with Auckland chosen")
        app.buttons["Done"].tap()

        // The dashboard updates once a second.
        sleep(3)
        let afterValue = ScreenTest.nazhigai(app)
        saveScreenshot("4 Dashboard after choosing Auckland")
        knownIssue("the dashboard keeps the old place until the app is restarted") {
            XCTAssertNotEqual(afterValue, beforeValue, "The dashboard still shows \(afterValue) after choosing Auckland")
        }

        // After a restart the dashboard does use Auckland.
        app.terminate()
        let relaunched = ScreenTest.launch(reset: false)
        sleep(3)
        let relaunchValue = ScreenTest.nazhigai(relaunched)
        saveScreenshot("5 Dashboard after restarting with Auckland")
        XCTAssertNotEqual(relaunchValue, beforeValue, "Even after a restart the dashboard shows Chennai's \(relaunchValue)")
    }

    /// Switches the language from the menu, checking each screen shows real words and not keys.
    @MainActor
    func testLanguageSwitch() throws {
        let app = ScreenTest.launch(extra: ["-is_manual_location", "YES", "-manual_lat", "13.0827", "-manual_long", "80.2707",
                                           "-manual_location_name", "Chennai", "-manual_time_zone", "Asia/Kolkata"])
        ScreenTest.answerSystemAlert(with: ScreenTest.deny, timeout: 3)
        sleep(2)
        XCTAssertEqual(ScreenTest.rawKeys(app), [], "English screen shows keys")
        saveScreenshot("1 English")

        let languages: [(menu: String, dialLabel: String, shot: String)] = [
            ("Tamil (தமிழ்)", "நாழிகை : விநாழிகை", "2 Tamil"),
            ("Sanskrit (संस्कृतम्)", "घटिका : विघटिका", "3 Sanskrit"),
            ("English", "Nazhigai : Vinazhigai", "4 Back to English"),
        ]
        for language in languages {
            ScreenTest.openMenu(app, item: "Language")
            let choice = app.buttons[language.menu]
            XCTAssertTrue(choice.waitForExistence(timeout: 5), "The language menu has no \(language.menu)")
            choice.tap()
            sleep(2)
            saveScreenshot(language.shot)
            XCTAssertEqual(ScreenTest.rawKeys(app), [], "\(language.menu) screen shows keys")
            let dialLabel = app.staticTexts["nazhigaiLabel"].label
            if language.menu == "English" {
                XCTAssertEqual(dialLabel, language.dialLabel)
            } else {
                knownIssue("the dial's Nazhigai label keeps the language the app started with") {
                    XCTAssertEqual(dialLabel, language.dialLabel, "The dial label is \(dialLabel) after choosing \(language.menu)")
                }
            }
        }
    }

    /// Adds an alarm and removes it again.
    @MainActor
    func testAddAndRemoveAlarm() throws {
        let app = ScreenTest.launch()
        ScreenTest.answerSystemAlert(with: ScreenTest.deny, timeout: 3)

        ScreenTest.openMenu(app, item: "Alarms")
        XCTAssertTrue(app.staticTexts["No Alarms Set"].waitForExistence(timeout: 5))
        saveScreenshot("1 No alarms")

        let bar = app.navigationBars["Nazhigai Alarms"]
        let add = bar.buttons["Add"].exists ? bar.buttons["Add"] : bar.buttons.element(boundBy: bar.buttons.count - 1)
        add.tap()
        let save = app.buttons["Save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5), "The new alarm sheet has no Save button")
        let label = app.textFields["Alarm Label"]
        if label.exists {
            label.tap()
            label.typeText("Sandhya")
        }
        saveScreenshot("2 New alarm")
        save.tap()
        // Saving asks for notification access the first time.
        ScreenTest.answerSystemAlert(with: ScreenTest.allow, timeout: 5)
        ScreenTest.answerSystemAlert(with: ScreenTest.allow, timeout: 2)

        let row = app.staticTexts["Sandhya"]
        XCTAssertTrue(row.waitForExistence(timeout: 5), "The new alarm isn't in the list")
        XCTAssertFalse(app.staticTexts["No Alarms Set"].exists)
        saveScreenshot("3 One alarm")

        row.swipeLeft()
        let delete = app.buttons["Delete"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5), "Swiping the alarm shows no Delete")
        delete.tap()
        XCTAssertTrue(app.staticTexts["No Alarms Set"].waitForExistence(timeout: 5), "The alarm is still listed after Delete")
        saveScreenshot("4 Alarm removed")
    }

    /// Settings links to the privacy policy, which opens in Safari.
    @MainActor
    func testPrivacyPolicyLink() throws {
        let app = ScreenTest.launch()
        ScreenTest.answerSystemAlert(with: ScreenTest.deny, timeout: 3)

        ScreenTest.openMenu(app, item: "Settings")
        let link = app.buttons["Privacy Policy"].exists ? app.buttons["Privacy Policy"] : app.links["Privacy Policy"]
        if !link.exists { app.swipeUp() }
        XCTAssertTrue(link.waitForExistence(timeout: 5), "Settings has no Privacy Policy link")
        saveScreenshot("1 Settings with the privacy policy link")

        link.tap()
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 15), "Tapping Privacy Policy didn't open Safari")
        let address = safari.textFields.matching(NSPredicate(format: "value CONTAINS 'github.com'")).firstMatch
        let addressButton = safari.buttons.matching(NSPredicate(format: "value CONTAINS 'github.com' OR label CONTAINS 'github.com'")).firstMatch
        _ = address.waitForExistence(timeout: 5) || addressButton.waitForExistence(timeout: 5)
        saveScreenshot("2 Privacy policy in Safari")
        XCTAssertTrue(address.exists || addressButton.exists, "Safari doesn't show the github.com address")
        app.activate()
    }
}
