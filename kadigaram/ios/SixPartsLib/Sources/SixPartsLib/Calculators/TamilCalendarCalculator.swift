import Foundation
import CoreLocation
import Solar

/// Tamil calendar calculator using Sankranti-based month determination
public class TamilCalendarCalculator {
    
    private let astronomicalCalculator: AstronomicalCalculator
    
    public init() {
        self.astronomicalCalculator = AstronomicalCalculator()
    }
    
    // MARK: - Types

    public enum Ritu: String, CaseIterable {
        case vasanta = "ritu_vasanta"
        case grishma = "ritu_grishma"
        case varsha = "ritu_varsha"
        case sharad = "ritu_sharad"
        case hemanta = "ritu_hemanta"
        case shishira = "ritu_shishira"
        
        public var localizedName: String {
            NSLocalizedString(self.rawValue, bundle: .main, comment: "Ritu Name")
        }
        
        public var iconName: String {
            return self.rawValue // e.g. "ritu_vasanta" matches file name "ritu_vasanta.png"
        }
    }



    // MARK: - Public API
    
    /// Calculate Tamil calendar date for given date/location
    ///
    /// The Tamil date belongs to the civil day in `timeZone`, so it doesn't change during the day.
    /// A month's day 1 is the day of its Sankranti if the Sun crosses before that day's sunset,
    /// otherwise the next day. So the month for a day is the Rasi the Sun is in at that day's sunset.
    ///
    /// - Parameters:
    ///   - date: Gregorian date and time
    ///   - location: Geographic coordinates
    ///   - timeZone: Local time zone; decides which civil day `date` falls on
    /// - Returns: Tamil date with month and day number
    public func calculateTamilDate(
        for date: Date,
        location: CLLocationCoordinate2D,
        timeZone: TimeZone
    ) -> TamilDate {
        let calendar = Self.calendar(in: timeZone)
        let dayStart = calendar.startOfDay(for: date)
        
        // Step 1: The month is the Rasi the Sun is in at this day's sunset
        let sunset = sunsetTime(onDayContaining: date, location: location, timeZone: timeZone)
        let sunPositionAtSunset = astronomicalCalculator.siderealSunLongitude(date: sunset)
        let rasiIndex = Int(sunPositionAtSunset / 30.0) % 12
        let monthName = tamilMonthName(for: rasiIndex)
        let rasiDegree = Double(rasiIndex) * 30.0
        let ritu = Self.ritu(forRasiIndex: rasiIndex)
        
        // Step 2: Find when the Sun entered this Rasi (on or before this day's sunset)
        guard let sankrantiTime = findSankranti(targetDegree: rasiDegree, searchEnd: sunset) else {
            // Fallback if Sankranti not found (should not happen in normal circumstances)
            return TamilDate(
                monthName: monthName,
                dayNumber: 1,
                sankrantiTimestamp: date,
                dayOneDate: dayStart,
                rasiDegree: rasiDegree,
                ritu: ritu
            )
        }
        
        // Step 3: Apply the sunset rule to find Day 1
        let dayOneDate = applySunsetRule(sankrantiTime: sankrantiTime, location: location, timeZone: timeZone)
        
        // Step 4: Count civil days from Day 1 in the local calendar
        let daysSinceDayOne = calendar.dateComponents([.day], from: dayOneDate, to: dayStart).day ?? 0
        let tamilDayNumber = daysSinceDayOne + 1
        
        return TamilDate(
            monthName: monthName,
            dayNumber: max(1, tamilDayNumber),
            sankrantiTimestamp: sankrantiTime,
            dayOneDate: dayOneDate,
            rasiDegree: rasiDegree,
            ritu: ritu
        )
    }
    
    /// Ritu (season) for a solar month, by Rasi index.
    /// 0-Chithirai, 1-Vaigasi: Vasanta; 2-Aani, 3-Aadi: Grishma; 4-Aavani, 5-Purattasi: Varsha;
    /// 6-Aippasi, 7-Karthigai: Sharad; 8-Margazhi, 9-Thai: Hemanta; 10-Masi, 11-Panguni: Shishira.
    static func ritu(forRasiIndex rasiIndex: Int) -> Ritu {
        switch rasiIndex % 12 {
        case 0, 1: return .vasanta
        case 2, 3: return .grishma
        case 4, 5: return .varsha
        case 6, 7: return .sharad
        case 8, 9: return .hemanta
        default:   return .shishira
        }
    }
    
    // MARK: - Sankranti Search
    
    /// Find Sankranti (Sun entering Rasi) using binary search
    ///
    /// - Parameters:
    ///   - targetDegree: Rasi boundary (0, 30, 60, ..., 330)
    ///   - searchEnd: End of search window (typically current date)
    /// - Returns: Sankranti timestamp, or nil if not found in 32-day window
/// - Returns: Sankranti timestamp (UTC)
public func findSankranti(targetDegree: Double, searchEnd: Date) -> Date? {
    // 1. Search Window: 32 days back is correct
    let searchStart = searchEnd.addingTimeInterval(-32 * 86400)
    
    var low = searchStart.timeIntervalSince1970
    var high = searchEnd.timeIntervalSince1970
    
    // 2. Optimization: Don't calculate dates inside loop, use TimeInterval (Double)
    // Run until precision is 1 second (not 60, go deeper for safety)
    while (high - low) > 1 { 
        let mid = (low + high) / 2
        let midDate = Date(timeIntervalSince1970: mid)
        let sunPos = astronomicalCalculator.siderealSunLongitude(date: midDate)
        
        // Handle 360/0 wrap-around (e.g., finding Aries ingress)
        // If target is 0 (Aries), and sun is 359.9, distance is -0.1 (Correct)
        var diff = sunPos - targetDegree
        
        // If we are crossing 360 -> 0 (Pisces to Aries)
        if diff > 180 { diff -= 360 }
        if diff < -180 { diff += 360 }

        if diff < 0 {
            // Sun is behind target -> Move forward
            low = mid
        } else {
            // Sun is past target -> Move backward
            high = mid
        }
    }
    
    return Date(timeIntervalSince1970: high)
}
    
    // MARK: - Sunset Rule
    
    /// Apply sunset rule to determine Day 1 date
    ///
    /// - Parameters:
    ///   - sankrantiTime: Exact Sankranti timestamp
    ///   - location: Geographic location
    ///   - timeZone: Local time zone; decides which civil day the Sankranti falls on
    /// - Returns: Start of the local day that is Day 1 of the Tamil month
    public func applySunsetRule(
        sankrantiTime: Date,
        location: CLLocationCoordinate2D,
        timeZone: TimeZone
    ) -> Date {
        let calendar = Self.calendar(in: timeZone)
        let sankrantiDayStart = calendar.startOfDay(for: sankrantiTime)
        let sunset = sunsetTime(onDayContaining: sankrantiTime, location: location, timeZone: timeZone)
        
        // Vakya/Thirukanitha rule:
        // If Sankranti occurs before sunset: that day is Day 1
        // If Sankranti occurs after sunset: next day is Day 1
        if sankrantiTime < sunset {
            return sankrantiDayStart
        } else {
            return calendar.date(byAdding: .day, value: 1, to: sankrantiDayStart)!
        }
    }
    
    /// Sunset on the local civil day that contains `date`.
    ///
    /// Solar works out sunset for the UTC calendar day of the date it is given, so it gets noon UTC
    /// on the local date. Passing the local midnight instead gives the previous day's sunset for places
    /// east of UTC, such as India, which made Day 1 land a day late.
    func sunsetTime(onDayContaining date: Date, location: CLLocationCoordinate2D, timeZone: TimeZone) -> Date {
        let localCalendar = Self.calendar(in: timeZone)
        let localDay = localCalendar.dateComponents([.year, .month, .day], from: date)
        var noonUTC = localDay
        noonUTC.hour = 12
        let utcCalendar = Self.calendar(in: TimeZone(identifier: "UTC")!)
        if let solarDay = utcCalendar.date(from: noonUTC),
           let sunset = Solar(for: solarDay, coordinate: location)?.sunset {
            return sunset
        }
        // Polar day or night: fall back to 6 PM local time
        return localCalendar.date(bySettingHour: 18, minute: 0, second: 0, of: date) ?? date
    }
    
    private static func calendar(in timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }
    
    // MARK: - Helper Methods
    
    /// Map Rasi index to Tamil month name (localization key)
    private func tamilMonthName(for rasiIndex: Int) -> String {
        let monthNames = [
            "month_chithirai",  // 0: Mesha (0-30°)
            "month_vaigasi",    // 1: Vrishabha (30-60°)
            "month_aani",       // 2: Mithuna (60-90°)
            "month_aadi",       // 3: Kataka (90-120°)
            "month_aavani",     // 4: Simha (120-150°)
            "month_purattasi",  // 5: Kanya (150-180°)
            "month_aippasi",    // 6: Tula (180-210°)
            "month_karthigai",  // 7: Vrishchika (210-240°)
            "month_margazhi",   // 8: Dhanus (240-270°)
            "month_thai",       // 9: Makara (270-300°)
            "month_masi",       // 10: Kumbha (300-330°)
            "month_panguni"     // 11: Meena (330-360°)
        ]
        
        let index = rasiIndex % 12
        return monthNames[index]
    }
}
