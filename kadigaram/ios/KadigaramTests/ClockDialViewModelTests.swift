//
//  ClockDialViewModelTests.swift
//  KadigaramTests
//
//  Created for Feature 006: Clock UI Improvements
//  Task: T013 - ClockDialViewModel Tests
//

import XCTest
@testable import kadigaram

@MainActor
final class ClockDialViewModelTests: XCTestCase {
    
    var viewModel: ClockDialViewModel!
    
    override func setUp() async throws {
        viewModel = ClockDialViewModel()
    }
    
    override func tearDown() async throws {
        viewModel.stopUpdating()
        viewModel = nil
    }
    
    // MARK: - Initialization Tests
    
    func testInitialization() {
        // Then
        XCTAssertNotNil(viewModel.currentTime)
        XCTAssertNotNil(viewModel.design)
    }
    
    func testInitializationWithCustomTime() {
        // Given
        let customTime = Date(timeIntervalSince1970: 1000000)
        
        // When
        let vm = ClockDialViewModel(currentTime: customTime)
        
        // Then
        XCTAssertEqual(vm.currentTime, customTime)
    }
    
    func testCurrentTimeTextIsA24HourClock() {
        for hour in [0, 9, 21] {
            let date = Calendar.current.date(bySettingHour: hour, minute: 5, second: 7, of: Date(timeIntervalSince1970: 1_800_000_000))!
            XCTAssertEqual(ClockDialViewModel(currentTime: date).currentTimeText, String(format: "%02d:05:07", hour))
        }
    }

    // MARK: - Update Time Tests
    
    func testUpdateTime() {
        // Given
        let oldTime = viewModel.currentTime
        
        // When - wait a tiny bit and update
        Thread.sleep(forTimeInterval: 0.01)
        viewModel.updateTime()
        
        // Then - time should have changed
        XCTAssertNotEqual(viewModel.currentTime, oldTime)
    }
    
    func testSetTime() {
        // Given
        let specificTime = Date(timeIntervalSince1970: 500000)
        
        // When
        viewModel.setTime(specificTime)
        
        // Then
        XCTAssertEqual(viewModel.currentTime, specificTime)
    }
    
    // MARK: - Design Application Tests
    
    func testApplyIconDesign() {
        // Given
        let iconColors = ImageColorExtraction.ExtractedColorPalette.default
        
        // When
        viewModel.applyIconDesign(iconColors: iconColors)
        
        // Then - design should have been updated
        XCTAssertNotNil(viewModel.design)
        XCTAssertNotNil(viewModel.design.colorPalette)
    }
    
    func testApplyCustomDesign() {
        // Given
        let customDesign = ClockDialDesign.default
        
        // When
        viewModel.applyDesign(customDesign)
        
        // Then
        XCTAssertEqual(viewModel.design.geometry.concentricRings, customDesign.geometry.concentricRings)
    }
    
    // MARK: - Preview Helper Tests
    
    func testPreviewHelper() {
        // When
        let previewVM = ClockDialViewModel.preview(hour: 10, minute: 10)
        
        // Then
        let calendar = Calendar.current
        XCTAssertEqual(calendar.component(.hour, from: previewVM.currentTime), 10)
        XCTAssertEqual(calendar.component(.minute, from: previewVM.currentTime), 10)
    }
}
