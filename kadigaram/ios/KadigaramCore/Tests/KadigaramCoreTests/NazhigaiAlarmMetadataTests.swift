import Foundation
import Testing
@testable import KadigaramCore

#if canImport(AlarmKit)
@available(iOS 26, *)
struct NazhigaiAlarmMetadataTests {
    @Test func usesTheLabelAsTitle() {
        let metadata = NazhigaiAlarmMetadata(alarmId: "a", nazhigai: 7, vinazhigai: 30, label: "Sandhya")
        #expect(metadata.displayTitle == "Sandhya")
    }

    @Test func fallsBackToADefaultTitle() {
        let metadata = NazhigaiAlarmMetadata(alarmId: "a", nazhigai: 7, vinazhigai: 30, label: "")
        #expect(metadata.displayTitle == "Nazhigai Alarm")
    }

    @Test func survivesAnEncodingRoundTrip() throws {
        // AlarmKit stores the metadata with the alarm and hands it to the widget
        // extension, so it must encode and decode without loss.
        let metadata = NazhigaiAlarmMetadata(alarmId: "id-1", nazhigai: 12, vinazhigai: 5, label: "Pooja")
        let data = try JSONEncoder().encode(metadata)
        let decoded = try JSONDecoder().decode(NazhigaiAlarmMetadata.self, from: data)
        #expect(decoded == metadata)
    }
}
#endif
