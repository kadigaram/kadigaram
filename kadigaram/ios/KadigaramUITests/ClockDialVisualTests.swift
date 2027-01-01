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
        
        // The running time since sunrise, and the caption under it that says so (issue #39)
        let time = app.staticTexts["timeSinceSunrise"]
        let caption = app.staticTexts["sinceSunriseLabel"]
        XCTAssertTrue(time.exists, "The running time should be visible")
        XCTAssertTrue(caption.exists, "The caption under the running time should be visible")
        XCTAssertEqual(caption.label, "since sunrise")
        XCTAssertGreaterThanOrEqual(caption.frame.minY, time.frame.midY, "The caption should be under the running time")
        
        // Take screenshot for manual verification
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "Main screen"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
