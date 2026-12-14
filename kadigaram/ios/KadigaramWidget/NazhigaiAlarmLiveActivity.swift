//
//  NazhigaiAlarmLiveActivity.swift
//  KadigaramWidget
//
//  The Live Activity AlarmKit shows on the Lock Screen and in the Dynamic
//  Island while a Nazhigai alarm is snoozed. AlarmKit expects a widget
//  extension to provide this whenever an alarm has a countdown, otherwise the
//  system may dismiss the alarm.
//

import ActivityKit
import AlarmKit
import KadigaramCore
import SwiftUI
import WidgetKit

struct NazhigaiAlarmLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AlarmAttributes<NazhigaiAlarmMetadata>.self) { context in
            NazhigaiAlarmLockScreenView(
                title: alarmTitle(context.attributes),
                tint: context.attributes.tintColor,
                state: context.state
            )
            .padding()
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(alarmTitle(context.attributes), systemImage: "alarm")
                        .font(.headline)
                        .foregroundStyle(context.attributes.tintColor)
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    NazhigaiAlarmTimeText(state: context.state)
                        .font(.title3)
                        .monospacedDigit()
                }
            } compactLeading: {
                Image(systemName: "alarm")
                    .foregroundStyle(context.attributes.tintColor)
            } compactTrailing: {
                NazhigaiAlarmTimeText(state: context.state)
                    .monospacedDigit()
                    .frame(maxWidth: 48)
            } minimal: {
                Image(systemName: "alarm")
                    .foregroundStyle(context.attributes.tintColor)
            }
            .keylineTint(context.attributes.tintColor)
        }
    }
}

private func alarmTitle(_ attributes: AlarmAttributes<NazhigaiAlarmMetadata>) -> String {
    let metadata: NazhigaiAlarmMetadata? = attributes.metadata
    return metadata?.displayTitle ?? "Nazhigai Alarm"
}

/// Time left until a snoozed alarm rings again.
struct NazhigaiAlarmTimeText: View {
    let state: AlarmPresentationState

    var body: some View {
        switch state.mode {
        case .countdown(let countdown):
            Text(countdown.fireDate, style: .timer)
                .multilineTextAlignment(.trailing)
        case .paused:
            Text("Paused")
        default:
            Text("Now")
        }
    }
}

struct NazhigaiAlarmLockScreenView: View {
    let title: String
    let tint: Color
    let state: AlarmPresentationState

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "alarm.fill")
                .font(.title2)
                .foregroundStyle(tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            NazhigaiAlarmTimeText(state: state)
                .font(.title2)
                .monospacedDigit()
        }
    }

    private var subtitle: String {
        switch state.mode {
        case .countdown:
            return "Snoozed"
        case .paused:
            return "Paused"
        default:
            return "Ringing"
        }
    }
}
