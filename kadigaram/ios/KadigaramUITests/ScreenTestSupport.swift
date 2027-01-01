import XCTest

/// Shared helpers for the screen tests. Each test starts the app with `-UITestMode` and a fixed date and place,
/// so screenshots look the same on every run, and saves named screenshots that CI uploads with the run.
@MainActor
enum ScreenTest {
    /// 09:00 in Chennai on 15 January 2027, the first day of Thai.
    static let fixedDate = "2027-01-15T09:00:00+05:30"

    static var springboard: XCUIApplication { XCUIApplication(bundleIdentifier: "com.apple.springboard") }

    /// Launches the app in test mode. `reset` clears saved settings and alarms first.
    @MainActor
    static func launch(reset: Bool = true, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-UITestMode", "-UITestFixedDate", fixedDate] + (reset ? ["-UITestReset"] : []) + extra
        app.launch()
        return app
    }

    /// Answers a system permission alert if one shows within `timeout`, pressing the first button
    /// whose label is in `buttons`. Returns the button it pressed.
    @MainActor
    @discardableResult
    static func answerSystemAlert(with buttons: [String], timeout: TimeInterval = 5) -> String? {
        let alert = springboard.alerts.firstMatch
        guard alert.waitForExistence(timeout: timeout) else { return nil }
        for label in buttons {
            let button = alert.buttons[label]
            if button.exists {
                button.tap()
                return label
            }
        }
        return nil
    }

    static let deny = ["Don’t Allow", "Don't Allow"]
    static let allow = ["Allow While Using App", "Allow", "Allow Once"]

    /// Opens the ••• menu and picks an item. A picker in the menu, such as Language, is labelled with its
    /// current value too ("Language, English"), so the item is matched by how its label starts.
    @MainActor
    static func openMenu(_ app: XCUIApplication, item: String) {
        let menu = app.buttons["mainMenu"]
        require(menu, in: app, timeout: 10, "The menu button isn't on the dashboard")
        menu.tap()
        let exact = app.buttons[item]
        var entry = exact.waitForExistence(timeout: 3) ? exact : button(app, startingWith: item)
        if !entry.waitForExistence(timeout: 2) {
            // A tap can be lost while the previous menu is still closing, so open the menu once more.
            print("MENU \(item) didn't show after the first tap, tapping the menu again")
            sleep(1)
            menu.tap()
            entry = exact.waitForExistence(timeout: 3) ? exact : button(app, startingWith: item)
        }
        require(entry, in: app, "The menu has no \(item)")
        entry.tap()
    }

    /// Picks a language from the menu's Language submenu. Taps on a menu can be lost while it animates,
    /// so this opens the menu and the submenu again, up to three times, until the language shows.
    @MainActor
    static func chooseLanguage(_ app: XCUIApplication, _ name: String) {
        let choice = app.buttons[name]
        for attempt in 1...3 {
            if !choice.exists {
                let submenu = button(app, startingWith: "Language")
                if submenu.exists { submenu.tap() } else { openMenu(app, item: "Language") }
            }
            // On a slow runner the submenu can still be opening or closing when the choice first shows,
            // and a plain tap() then fails the test. Wait until the choice can be tapped, tap its
            // middle, and count it as chosen once the menu has closed.
            if waitUntilHittable(choice, timeout: 6) {
                choice.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                if waitUntilGone(choice, timeout: 4) { return }
                print("MENU \(name) still shown after tapping it on attempt \(attempt)")
            } else {
                print("MENU \(name) not tappable on attempt \(attempt)")
            }
        }
        dump(app, because: "Couldn't choose \(name) from the language menu")
        XCTFail("Couldn't choose \(name) from the language menu")
    }

    /// True once `element` exists, can be tapped and has a real frame, within `timeout` seconds.
    @MainActor
    static func waitUntilHittable(_ element: XCUIElement, timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            if element.exists && element.isHittable && element.frame.minX.isFinite && !element.frame.isEmpty {
                return true
            }
            Thread.sleep(forTimeInterval: 0.5)
        } while Date() < deadline
        return false
    }

    /// True once `element` no longer exists, within `timeout` seconds.
    @MainActor
    static func waitUntilGone(_ element: XCUIElement, timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while element.exists && Date() < deadline { Thread.sleep(forTimeInterval: 0.5) }
        return !element.exists
    }

    /// Waits for `element`, and if it never shows, prints the screen's element tree to the test log
    /// so the failure can be understood from the CI log alone, then fails the test.
    @MainActor
    static func require(_ element: XCUIElement, in app: XCUIApplication, timeout: TimeInterval = 5,
                        _ message: String, file: StaticString = #filePath, line: UInt = #line) {
        if element.waitForExistence(timeout: timeout) { return }
        dump(app, because: message)
        XCTFail(message, file: file, line: line)
    }

    /// Prints the app's element tree to the test log, marked so it is easy to find.
    @MainActor
    static func dump(_ app: XCUIApplication, because reason: String) {
        let lines = app.debugDescription.split(separator: "\n").prefix(250)
        print("UI-TREE-BEGIN \(reason)\n" + lines.joined(separator: "\n") + "\nUI-TREE-END")
    }

    /// The first button whose accessibility label starts with `prefix`. SwiftUI joins the texts inside a
    /// button into one label, such as "Location, Chennai, Tamil Nadu".
    static func button(_ app: XCUIApplication, startingWith prefix: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
    }

    /// The Nazhigai : Vinazhigai value on the dial, such as "06 : 02".
    @MainActor
    static func nazhigai(_ app: XCUIApplication) -> String {
        let value = app.staticTexts["nazhigaiValue"]
        XCTAssertTrue(value.waitForExistence(timeout: 10), "The dial shows no Nazhigai value")
        return value.label
    }

    /// "06 : 01" as a count of vinazhigai since sunrise (6 × 60 + 1). The test clock runs on from the
    /// fixed date, so two readings a minute apart differ by a few vinazhigai; a new place differs by far more.
    static func vinazhigai(_ text: String) -> Int {
        let parts = text.split(separator: ":").map { Int($0.trimmingCharacters(in: .whitespaces)) ?? 0 }
        return parts.count == 2 ? parts[0] * 60 + parts[1] : 0
    }

    /// True when two dial readings are far enough apart (over 24 minutes) to be different places.
    static func differentPlace(_ a: String, _ b: String) -> Bool {
        abs(vinazhigai(a) - vinazhigai(b)) > 60
    }

    /// The date line under the Gregorian date, such as "Parabhava • Thai 1 • Sapthami (S)".
    @MainActor
    static func dateLine(_ app: XCUIApplication) -> String {
        let line = app.staticTexts["vedicDateLine"]
        return line.exists ? line.label : "(no date line)"
    }

    /// True when some text on the screen contains `words`.
    @MainActor
    static func shows(_ app: XCUIApplication, _ words: String) -> Bool {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch.exists
    }

    /// Every piece of text on screen that looks like an untranslated key, such as month_thai.
    @MainActor
    static func rawKeys(_ app: XCUIApplication) -> [String] {
        let key = try! NSRegularExpression(pattern: "\\b[a-z]+_[a-z_]+\\b")
        return app.staticTexts.allElementsBoundByIndex.compactMap { element -> String? in
            let label = element.label
            let range = NSRange(label.startIndex..., in: label)
            return key.firstMatch(in: label, range: range) != nil ? label : nil
        }
    }
}

extension XCTestCase {
    /// Saves a screenshot of the whole screen under `name`, kept with the test results.
    @MainActor
    func saveScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Runs `assertion` as a known issue that is expected to fail. It is strict, so once the app is fixed
    /// the test fails and asks for the known issue to be removed. The test carries on after it even when
    /// `continueAfterFailure` is false, so the checks after it still run.
    func knownIssue(_ reason: String, _ assertion: () -> Void) {
        let options = XCTExpectedFailure.Options()
        options.isStrict = true
        let carryOn = continueAfterFailure
        continueAfterFailure = true
        defer { continueAfterFailure = carryOn }
        XCTExpectFailure("Known issue: \(reason). If this now passes, remove the knownIssue wrapper.", options: options, failingBlock: assertion)
    }
}
