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
        
        // Check for time since sunrise label (dynamic, but exists)
        // We can't predict exact text, but we can check if there's a Monospaced font text?
        // Hard to check font in UI Test.
        
        // Take screenshot for manual verification
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "Main screen"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
