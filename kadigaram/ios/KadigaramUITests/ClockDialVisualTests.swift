//
//  ClockDialVisualTests.swift
//  KadigaramUITests
//
//  Created for Feature 006: Clock UI Improvements
//

import XCTest

final class ClockDialVisualTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testClockDialAppearance() throws {
        let app = ScreenTest.launch()
        ScreenTest.answerSystemAlert(with: ScreenTest.deny, timeout: 3)
        
        // Verify key elements exist
        // Note: SwiftUI views might not expose accessible identifiers unless set.
        // We assume accessibilityIdentifier("AdaptiveClockDial") was set or we look for text.
        
        // Check for static text elements if identifiers aren't available
        // "Nazhigai" label should be present
        let nazhigaiLabel = app.staticTexts["Nazhigai : Vinazhigai"]
        XCTAssertTrue(nazhigaiLabel.waitForExistence(timeout: 10), "Nazhigai label should be visible")
        
        XCTAssertTrue(app.buttons["timeSinceSunrise"].exists, "The running time should be visible")
        XCTAssertFalse(app.staticTexts["elapsedTooltip"].exists, "No tooltip should be open at the start")
        
        // Take screenshot for manual verification
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "Main screen"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// A tap on the running time says what it counts, and a tap on the moving sun shows the current time (issue #39).
    @MainActor
    func testDialTooltips() throws {
        let app = ScreenTest.launch()
        ScreenTest.answerSystemAlert(with: ScreenTest.deny, timeout: 3)
        let time = app.buttons["timeSinceSunrise"]
        ScreenTest.require(time, in: app, timeout: 10, "The dial shows no running time")

        let elapsedTip = app.staticTexts["elapsedTooltip"]
        time.tap()
        ScreenTest.require(elapsedTip, in: app, "Tapping the running time opens no tooltip")
        XCTAssertEqual(elapsedTip.label, "Elapsed time since sunrise")
        XCTAssertGreaterThan(elapsedTip.frame.minY, time.frame.midY + 4, "The tooltip covers the running time")
        saveScreenshot("Tooltip on the running time")

        // Tapping the sun closes the other tooltip, if it is still open, and opens its own.
        let sunTip = app.staticTexts["sunTooltip"]
        app.buttons["dialSun"].tap()
        ScreenTest.require(sunTip, in: app, "Tapping the sun opens no tooltip")
        let label = sunTip.label
        saveScreenshot("Tooltip on the sun")
        XCTAssertNotNil(label.range(of: "^Current time \\d\\d:\\d\\d:\\d\\d$", options: .regularExpression),
                        "The sun's tooltip says \(label)")
        XCTAssertFalse(elapsedTip.exists, "Both tooltips are open")

        // It closes by itself after a few seconds.
        XCTAssertTrue(ScreenTest.waitUntilGone(sunTip, timeout: 15), "The sun's tooltip stays open")
    }
}
