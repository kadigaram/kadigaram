import XCTest
import CoreLocation
@testable import KadigaramCore
import SixPartsLib

/// VedicEngine now works out sunrise itself (through SixPartsLib), so these tests
/// read the sunrise it used and check the count from there, instead of passing
/// in a made-up sunrise as the older API allowed.
final class VedicEngineTests: XCTestCase {
    var engine: VedicEngine!

    private let chennai = CLLocationCoordinate2D(latitude: 13.0827, longitude: 80.2707)
    private let ist = TimeZone(identifier: "Asia/Kolkata")!

    override func setUp() {
        super.setUp()
        engine = VedicEngine()
    }

    /// Noon in Chennai on 14 January 2024 (06:30 UTC).
    private var middayChennai: Date { Date(timeIntervalSince1970: 1705213800) }

    private func vedicTime(at date: Date) -> VedicTime {
        engine.calculateVedicTime(
            date: date,
            location: chennai,
            astronomicalEngine: SolarAstronomicalEngine(),
            timeZone: ist
        )
    }

    func testNazhigaiCalculationAtSunrise() {
        let sunrise = vedicTime(at: middayChennai).sunrise
        // One second after sunrise, so rounding can't tip it back to the previous day.
        let time = vedicTime(at: sunrise.addingTimeInterval(1))

        XCTAssertEqual(time.sunrise, sunrise, "Same day, so the same sunrise should be used")
        XCTAssertEqual(time.nazhigai, 0)
        XCTAssertEqual(time.vinazhigai, 0)
    }

    func testNazhigaiCalculationOneHourAfterSunrise() {
        // 1 hour = 60 minutes = 2.5 nazhigai (1 nazhigai = 24 minutes)
        let sunrise = vedicTime(at: middayChennai).sunrise
        let time = vedicTime(at: sunrise.addingTimeInterval(3600 + 1))

        XCTAssertEqual(time.sunrise, sunrise, "Same day, so the same sunrise should be used")
        XCTAssertEqual(time.nazhigai, 2)
        XCTAssertEqual(time.vinazhigai, 30) // 0.5 * 60 = 30
    }
}
