import Foundation

#if canImport(AlarmKit)
import AlarmKit

/// Metadata attached to every Nazhigai alarm scheduled with AlarmKit.
///
/// It lives in KadigaramCore so that the app, which schedules alarms, and the
/// widget extension, which draws the alarm's Live Activity, share one type.
@available(iOS 26, *)
public struct NazhigaiAlarmMetadata: AlarmMetadata {
    public var alarmId: String
    public var nazhigai: Int
    public var vinazhigai: Int
    public var label: String

    public init(alarmId: String, nazhigai: Int, vinazhigai: Int, label: String) {
        self.alarmId = alarmId
        self.nazhigai = nazhigai
        self.vinazhigai = vinazhigai
        self.label = label
    }

    /// The title to show for this alarm: its label, or a default when it has none.
    public var displayTitle: String {
        label.isEmpty ? "Nazhigai Alarm" : label
    }
}
#endif
