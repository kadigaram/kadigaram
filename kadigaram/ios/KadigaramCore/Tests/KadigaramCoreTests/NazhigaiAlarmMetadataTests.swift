import Foundation
import Testing
@testable import KadigaramCore

#if canImport(AlarmKit)
// @Test functions can't carry @available, so each test checks for iOS 26 itself.
struct NazhigaiAlarmMetadataTests {
    @Test func usesTheLabelAsTitle() {
        guard #available(iOS 26, *) else { return }
        let metadata = NazhigaiAlarmMetadata(alarmId: "a", nazhigai: 7, vinazhigai: 30, label: "Sandhya")
        #expect(metadata.displayTitle == "Sandhya")
    }

    @Test func fallsBackToADefaultTitle() {
        guard #available(iOS 26, *) else { return }
        let metadata = NazhigaiAlarmMetadata(alarmId: "a", nazhigai: 7, vinazhigai: 30, label: "")
        #expect(metadata.displayTitle == "Nazhigai Alarm")
    }

    @Test func survivesAnEncodingRoundTrip() throws {
        guard #available(iOS 26, *) else { return }
        // AlarmKit stores the metadata with the alarm and hands it to the widget
        // extension, so it must encode and decode without loss.
        let metadata = NazhigaiAlarmMetadata(alarmId: "id-1", nazhigai: 12, vinazhigai: 5, label: "Pooja")
        let data = try JSONEncoder().encode(metadata)
        let decoded = try JSONDecoder().decode(NazhigaiAlarmMetadata.self, from: data)
        #expect(decoded == metadata)
    }
}
#endif
