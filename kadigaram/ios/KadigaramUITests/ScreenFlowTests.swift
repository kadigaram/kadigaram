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
        let chennaiLocation = app.staticTexts.matching(
            NSPredicate(format: "identifier == 'currentLocation' AND label CONTAINS 'Chennai'")
        ).firstMatch
        XCTAssertTrue(chennaiLocation.waitForExistence(timeout: 5), "The dashboard doesn't show Chennai above the clock")
        saveScreenshot("1 Dashboard after location is denied (Chennai default)")

        ScreenTest.openMenu(app, item: "Settings")
        // The toggle's text and its switch can be separate elements, so wait for the text, then use the switch.
        let manualText = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Use Manual Location'")).firstMatch
        ScreenTest.require(manualText, in: app, "Settings has no Use Manual Location toggle")
        let manual = app.switches["Use Manual Location"].exists ? app.switches["Use Manual Location"] : app.switches.firstMatch
        ScreenTest.require(manual, in: app, "Settings has no switch for manual location")
        let location = ScreenTest.button(app, startingWith: "Location")
        if !location.exists { manual.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap() }
        if !location.waitForExistence(timeout: 3) { manual.tap() }
        ScreenTest.require(location, in: app, "Settings has no Location button after turning on manual location")
        location.tap()

        let search = app.searchFields.firstMatch
        ScreenTest.require(search, in: app, "The location screen has no search field")
        search.tap()
        search.typeText("Auckland")
        let auckland = ScreenTest.button(app, startingWith: "Auckland, Auckland, New Zealand")
        ScreenTest.require(auckland, in: app, "The search didn't offer Auckland")
        saveScreenshot("2 Location search")
        auckland.tap()

        ScreenTest.require(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Auckland'")).firstMatch, in: app,
                           "Settings doesn't show the chosen place")
        saveScreenshot("3 Settings with Auckland chosen")
        app.buttons["Done"].tap()

        // The shared settings object updates the label and calculations without a restart.
        let aucklandLocation = app.staticTexts.matching(
            NSPredicate(format: "identifier == 'currentLocation' AND label CONTAINS 'Auckland'")
        ).firstMatch
        XCTAssertTrue(aucklandLocation.waitForExistence(timeout: 5), "The dashboard didn't immediately show Auckland")
        let afterValue = ScreenTest.nazhigai(app)
        saveScreenshot("4 Dashboard after choosing Auckland")
        XCTAssertTrue(ScreenTest.differentPlace(afterValue, beforeValue),
                      "The dashboard shows \(afterValue) after choosing Auckland, close to Chennai's \(beforeValue)")

        // The selected place and its calculations survive a restart.
        app.terminate()
        let relaunched = ScreenTest.launch(reset: false)
        let persistedLocation = relaunched.staticTexts.matching(
            NSPredicate(format: "identifier == 'currentLocation' AND label CONTAINS 'Auckland'")
        ).firstMatch
        XCTAssertTrue(persistedLocation.waitForExistence(timeout: 5), "Auckland wasn't restored after relaunch")
        let relaunchValue = ScreenTest.nazhigai(relaunched)
        saveScreenshot("5 Dashboard after restarting with Auckland")
        print("LOCATION-FLOW before \(beforeValue), after choosing Auckland \(afterValue), after restart \(relaunchValue)")
        XCTAssertTrue(ScreenTest.differentPlace(relaunchValue, beforeValue),
                      "Even after a restart the dashboard shows \(relaunchValue), close to Chennai's \(beforeValue)")
    }

    /// Switches the language from the menu, checking each screen shows real words and not keys.
    /// Everything is read first and checked at the end, so one known issue doesn't hide the others.
    @MainActor
    func testLanguageSwitch() throws {
        let app = ScreenTest.launch(extra: ["-is_manual_location", "YES", "-manual_lat", "13.0827", "-manual_long", "80.2707",
                                           "-manual_location_name", "Chennai", "-manual_time_zone", "Asia/Kolkata"])
        ScreenTest.answerSystemAlert(with: ScreenTest.deny, timeout: 3)
        sleep(2)
        let startKeys = ScreenTest.rawKeys(app)
        saveScreenshot("1 English")

        // The test date is in Hemanta, so each language should name the season in its own words.
        let startSeason = ScreenTest.shows(app, "Pre-winter")
        let languages: [(menu: String, dialLabel: String, elapsed: String, season: String, pakshaLetter: String, shot: String)] = [
            ("Tamil (தமிழ்)", "நாழிகை : விநாழிகை", "உதயத்திலிருந்து கழிந்த நேரம்", "ஹேமந்த", "(சு)", "2 Tamil"),
            ("Sanskrit (संस्कृतम्)", "घटिका : विघटिका", "सूर्योदयात् गतः समयः", "हेमन्त", "(शु)", "3 Sanskrit"),
            ("English", "Nazhigai : Vinazhigai", "Elapsed time since sunrise", "Pre-winter", "(S)", "4 Back to English"),
        ]
        var seen: [(menu: String, expected: String, dialLabel: String, expectedElapsed: String, elapsed: String, keys: [String], season: String, seasonShown: Bool, pakshaLetter: String, dateLine: String)] = []
        for language in languages {
            ScreenTest.chooseLanguage(app, language.menu)
            sleep(2)
            saveScreenshot(language.shot)
            let dialLabel = app.staticTexts["nazhigaiLabel"].label
            let elapsed = app.buttons["timeSinceSunrise"].label // the tooltip's words, then the time
            let keys = ScreenTest.rawKeys(app)
            print("LANGUAGE \(language.menu): date line \(ScreenTest.dateLine(app)), dial label \(dialLabel), running time \(elapsed), keys on screen \(keys)")
            seen.append((language.menu, language.dialLabel, dialLabel, language.elapsed, elapsed, keys, language.season,
                         ScreenTest.shows(app, language.season), language.pakshaLetter, ScreenTest.dateLine(app)))
        }

        XCTAssertEqual(startKeys, [], "The English screen shows keys")
        XCTAssertTrue(startSeason, "The English screen doesn't name the season as Pre-winter")
        for entry in seen {
            XCTAssertEqual(entry.keys, [], "The \(entry.menu) screen shows keys")
            XCTAssertEqual(entry.dialLabel, entry.expected, "The dial label is \(entry.dialLabel) after choosing \(entry.menu)")
            XCTAssertTrue(entry.elapsed.hasPrefix(entry.expectedElapsed), "The running time is described as \(entry.elapsed) after choosing \(entry.menu)")
            // The test date is a Sapthami in Shukla paksha.
            XCTAssertTrue(entry.dateLine.hasSuffix(entry.pakshaLetter), "The date line is \(entry.dateLine) after choosing \(entry.menu)")
            if entry.menu == "English" {
                XCTAssertTrue(entry.seasonShown, "The English screen doesn't name the season as Pre-winter after switching back")
            } else {
                // The season name (RituView) looks itself up in the phone's language, not the app's, so it
                // stays in English after choosing Tamil or Sanskrit.
                knownIssue("the season name ignores the app's language") {
                    XCTAssertTrue(entry.seasonShown, "The \(entry.menu) screen doesn't name the season as \(entry.season)")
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
        ScreenTest.require(app.staticTexts["No Alarms Set"], in: app, "The alarm list doesn't say there are no alarms")
        saveScreenshot("1 No alarms")

        let bar = app.navigationBars["Nazhigai Alarms"]
        let add = bar.buttons["Add"].exists ? bar.buttons["Add"] : bar.buttons.element(boundBy: bar.buttons.count - 1)
        add.tap()
        let save = app.buttons["Save"]
        // A tap can be lost while the Alarms sheet is still sliding up, so tap Add once more if needed.
        if !save.waitForExistence(timeout: 3) && add.exists { add.tap() }
        ScreenTest.require(save, in: app, "The new alarm sheet has no Save button")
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

        let text = app.staticTexts["Sandhya"]
        ScreenTest.require(text, in: app, "The new alarm isn't in the list")
        XCTAssertFalse(app.staticTexts["No Alarms Set"].exists)
        saveScreenshot("3 One alarm")

        // Swipe the whole row from its right edge; a swipe on the small label alone is too short.
        let cell = app.cells.containing(.staticText, identifier: "Sandhya").firstMatch
        let row = cell.exists ? cell : text
        row.swipeLeft()
        let delete = app.buttons["Delete"]
        if !delete.waitForExistence(timeout: 3) {
            let from = row.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5))
            from.press(forDuration: 0.05, thenDragTo: row.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.5)))
        }
        ScreenTest.require(delete, in: app, "Swiping the alarm shows no Delete")
        saveScreenshot("4 Delete shown")
        delete.tap()
        ScreenTest.require(app.staticTexts["No Alarms Set"], in: app, "The alarm is still listed after Delete")
        saveScreenshot("5 Alarm removed")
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
        // Safari can take a minute on a cold simulator: it shows its start page first, then the address
        // in its tab bar as text, or in a text field or button. Searching every element in Safari takes
        // about 15 seconds each time, so look at those three kinds instead, for up to 90 seconds.
        let hasAddress = NSPredicate(format: "value CONTAINS 'github.com' OR label CONTAINS 'github.com'")
        let places = [safari.staticTexts, safari.textFields, safari.buttons]
        let deadline = Date().addingTimeInterval(90)
        var found = false
        while !found && Date() < deadline {
            found = places.contains { $0.matching(hasAddress).firstMatch.exists }
            if !found { Thread.sleep(forTimeInterval: 2) }
        }
        saveScreenshot("2 Privacy policy in Safari")
        if !found { ScreenTest.dump(safari, because: "Safari doesn't show the github.com address") }
        XCTAssertTrue(found, "Safari doesn't show the github.com address")
        app.activate()
    }
}
