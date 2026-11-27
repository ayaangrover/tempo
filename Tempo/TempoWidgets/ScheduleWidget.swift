//
//  ScheduleWidget.swift
//  TempoWidgets
//
//  Created by Ayaan Grover on 11/9/26.
//

import SwiftUI
import WidgetKit

struct ScheduleWidget: Widget {
    let kind = "TempoSchedule"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ScheduleTimelineProvider()) { entry in
            ScheduleWidgetView(entry: entry)
        }
        .configurationDisplayName("Class Countdown")
        .description("See your current class, how long is left, and what's next.")
        .supportedFamilies([
            .systemSmall, .systemMedium, .systemLarge,
            .accessoryCircular, .accessoryRectangular, .accessoryInline
        ])
    }
}

struct ScheduleWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ScheduleEntry

    private var accent: Color {
        entry.status.featuredPeriod?.color ?? .purple
    }

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular:
                AccessoryCircularView(entry: entry)
            case .accessoryRectangular:
                AccessoryRectangularView(entry: entry)
            case .accessoryInline:
                AccessoryInlineView(entry: entry)
            case .systemMedium:
                MediumScheduleView(entry: entry)
            case .systemLarge:
                LargeScheduleView(entry: entry)
            default:
                NowSummaryView(entry: entry)
            }
        }
        .containerBackground(for: .widget) {
            LinearGradient(
                colors: [accent.opacity(0.28), accent.opacity(0.06)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
}

// MARK: - Small

/// The current class with a big countdown. Also the left half of the medium widget.
struct NowSummaryView: View {
    let entry: ScheduleEntry

    var body: some View {
        let status = entry.status
        VStack(alignment: .leading, spacing: 4) {
            StatusBadge(status: status)

            switch status {
            case .inPeriod(let period, _):
                periodText(period)
                Spacer(minLength: 2)
                if let start = period.startDate, let end = period.endDate {
                    countdown(to: end, caption: "left")
                    ProgressView(timerInterval: start...end, countsDown: false) {
                        EmptyView()
                    } currentValueLabel: {
                        EmptyView()
                    }
                    .tint(period.color)
                }

            case .passing(_, let next), .beforeSchool(let next):
                periodText(next)
                Spacer(minLength: 2)
                if let start = next.startDate {
                    countdown(to: start, caption: "until start")
                }

            case .afterSchool, .noSchool:
                Spacer(minLength: 2)
                TomorrowSummary(tomorrow: entry.tomorrow)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func periodText(_ period: Period) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(period.displayName)
                .font(.headline)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            Text(period.detailText ?? period.timeRange)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    private func countdown(to end: Date, caption: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            CountdownText(from: entry.date, to: end)
                .font(.system(size: 28, weight: .semibold, design: .rounded))
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            Text(caption)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
}

/// A small colored pill like "● NOW".
struct StatusBadge: View {
    let status: DayStatus

    var body: some View {
        Label(status.label, systemImage: status.symbolName)
            .font(.caption2.weight(.bold))
            .foregroundStyle(status.featuredPeriod?.color ?? .purple)
            .labelStyle(.titleAndIcon)
            .lineLimit(1)
    }
}

// MARK: - Medium

struct MediumScheduleView: View {
    let entry: ScheduleEntry

    /// Periods after the featured one.
    private var upcoming: [Period] {
        let featuredID = entry.status.featuredPeriod?.id
        return entry.remainingPeriods.filter { $0.id != featuredID && ($0.startDate ?? .distantPast) > entry.date }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            NowSummaryView(entry: entry)

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text(upcoming.isEmpty ? (entry.schedule?.title ?? "Today") : "UP NEXT")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)

                if upcoming.isEmpty {
                    Text(entry.status == .afterSchool ? "That's a wrap for today." : "No more classes today.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(upcoming.prefix(3)) { period in
                        PeriodLine(period: period)
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct PeriodLine: View {
    let period: Period
    var isCurrent = false

    var body: some View {
        HStack(spacing: 6) {
            Capsule()
                .fill(period.color)
                .frame(width: 3, height: 26)
            VStack(alignment: .leading, spacing: 0) {
                Text(period.displayName)
                    .font(.caption.weight(isCurrent ? .bold : .semibold))
                    .lineLimit(1)
                Text(period.timeRange)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }
}

// MARK: - Large

struct LargeScheduleView: View {
    let entry: ScheduleEntry

    var body: some View {
        let status = entry.status
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.schedule?.title ?? "Today")
                        .font(.headline)
                    StatusBadge(status: status)
                }
                Spacer()
                if let interval = status.countdownInterval {
                    CountdownText(from: entry.date, to: interval.end)
                        .font(.system(.title2, design: .rounded, weight: .semibold))
                        .multilineTextAlignment(.trailing)
                }
            }

            if let schedule = entry.schedule, !schedule.schedule.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(schedule.schedule.prefix(9)) { period in
                        let isCurrent = period.id == status.currentPeriod?.id
                        let isPast = (period.endDate ?? .distantFuture) <= entry.date
                        HStack {
                            PeriodLine(period: period, isCurrent: isCurrent)
                            Spacer()
                            if isCurrent {
                                Image(systemName: "bell.fill")
                                    .font(.caption)
                                    .foregroundStyle(period.color)
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(isCurrent ? period.color.opacity(0.18) : .clear)
                        )
                        .opacity(isPast ? 0.5 : 1)
                    }
                }
            } else {
                Spacer()
                TomorrowSummary(tomorrow: entry.tomorrow)
            }
            Spacer(minLength: 0)
        }
    }
}

// MARK: - Previews

#Preview("Small", as: .systemSmall) {
    ScheduleWidget()
} timeline: {
    ScheduleEntry(date: .now, schedule: .sample(around: .now))
    ScheduleEntry(date: .now.addingTimeInterval(37 * 60), schedule: .sample(around: .now))
}

#Preview("Medium", as: .systemMedium) {
    ScheduleWidget()
} timeline: {
    ScheduleEntry(date: .now, schedule: .sample(around: .now))
}

#Preview("Large", as: .systemLarge) {
    ScheduleWidget()
} timeline: {
    ScheduleEntry(date: .now, schedule: .sample(around: .now))
}

#Preview("Rectangular", as: .accessoryRectangular) {
    ScheduleWidget()
} timeline: {
    ScheduleEntry(date: .now, schedule: .sample(around: .now))
}

#Preview("Circular", as: .accessoryCircular) {
    ScheduleWidget()
} timeline: {
    ScheduleEntry(date: .now, schedule: .sample(around: .now))
}

