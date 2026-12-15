//
//  OrientationTests.swift
//  KadigaramUITests
//
//  Created for Feature 006: Clock UI Improvements
//

import XCTest

final class OrientationTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testOrientationChange() throws {
        let app = ScreenTest.launch()
        ScreenTest.answerSystemAlert(with: ScreenTest.deny, timeout: 3)
        XCTAssertTrue(app.staticTexts["nazhigaiValue"].waitForExistence(timeout: 10), "The dial isn't showing")

        // Landscape: the dial and the menu should both still be on screen.
        XCUIDevice.shared.orientation = .landscapeLeft
        Thread.sleep(forTimeInterval: 1.0)
        XCTAssertTrue(app.staticTexts["nazhigaiValue"].isHittable, "The dial value is off screen in landscape")
        XCTAssertTrue(app.buttons["mainMenu"].isHittable, "The menu is off screen in landscape")
        saveScreenshot("Landscape")

        XCUIDevice.shared.orientation = .portrait
        Thread.sleep(forTimeInterval: 1.0)
        XCTAssertTrue(app.staticTexts["nazhigaiValue"].isHittable, "The dial value is off screen after turning back")
        XCTAssertTrue(app.buttons["mainMenu"].isHittable)
        saveScreenshot("Portrait again")
    }

    @MainActor
    func testRapidRotation() throws {
        let app = ScreenTest.launch()
        ScreenTest.answerSystemAlert(with: ScreenTest.deny, timeout: 3)

        for _ in 0..<5 {
            XCUIDevice.shared.orientation = .landscapeRight
            Thread.sleep(forTimeInterval: 0.5)
            XCUIDevice.shared.orientation = .portrait
            Thread.sleep(forTimeInterval: 0.5)
        }
        
        // Still running, and the dial still shows a value.
        XCTAssertEqual(app.state, .runningForeground)
        XCTAssertTrue(app.staticTexts["nazhigaiValue"].waitForExistence(timeout: 5))
    }
}
