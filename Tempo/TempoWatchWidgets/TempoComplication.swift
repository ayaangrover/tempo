//
//  TempoComplication.swift
//  TempoWatchWidgets
//
//  Created by Ayaan Grover on 11/9/26.
//

import SwiftUI
import WidgetKit

struct TempoComplication: Widget {
    let kind = "TempoComplication"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ScheduleTimelineProvider()) { entry in
            ComplicationView(entry: entry)
                // Shown in the Smart Stack; watch faces ignore it.
                .containerBackground((entry.status.featuredPeriod?.color ?? .purple).gradient.opacity(0.3), for: .widget)
        }
        .configurationDisplayName("Class Countdown")
        .description("Your current class and how long is left.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}

struct ComplicationView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ScheduleEntry

    var body: some View {
        switch family {
        case .accessoryCorner:
            CornerComplicationView(entry: entry)
        case .accessoryRectangular:
            AccessoryRectangularView(entry: entry)
        case .accessoryInline:
            AccessoryInlineView(entry: entry)
        default:
            AccessoryCircularView(entry: entry)
        }
    }
}

/// Corner complications show a small symbol with a curved gauge or label along the bezel.
struct CornerComplicationView: View {
    let entry: ScheduleEntry

    var body: some View {
        let status = entry.status
        Image(systemName: status.symbolName)
            .font(.title3)
            .widgetAccentable()
            .widgetLabel {
                if let interval = status.countdownInterval, let start = interval.start, start < interval.end {
                    ProgressView(timerInterval: start...interval.end, countsDown: true) {
                        EmptyView()
                    } currentValueLabel: {
                        Text(timerInterval: entry.date...interval.end, countsDown: true)
                    }
                    .tint(status.featuredPeriod?.color ?? .orange)
                } else if let next = status.upcomingPeriod, let start = next.startDate {
                    Text("\(next.displayName) \(start.formatted(date: .omitted, time: .shortened))")
                } else {
                    Text("Done")
                }
            }
    }
}

#Preview("Circular", as: .accessoryCircular) {
    TempoComplication()
} timeline: {
    ScheduleEntry(date: .now, schedule: .sample(around: .now))
}

#Preview("Rectangular", as: .accessoryRectangular) {
    TempoComplication()
} timeline: {
    ScheduleEntry(date: .now, schedule: .sample(around: .now))
}

#Preview("Corner", as: .accessoryCorner) {
    TempoComplication()
} timeline: {
    ScheduleEntry(date: .now, schedule: .sample(around: .now))
}
