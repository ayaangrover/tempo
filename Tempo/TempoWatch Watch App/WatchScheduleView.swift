//
//  WatchScheduleView.swift
//  TempoWatch Watch App
//
//  Created by Ayaan Grover on 11/8/26.
//

import SwiftUI

/// The full list of periods for the selected day, with the current one highlighted.
struct WatchScheduleView: View {
    let date: Date
    let schedule: ScheduleResponse?
    let isLoading: Bool
    let error: String?
    var refresh: () async -> Void

    private var isToday: Bool { Calendar.current.isDateInToday(date) }

    var body: some View {
        Group {
            if let schedule {
                if schedule.schedule.isEmpty {
                    StatusMessage(
                        symbol: "calendar.badge.exclamationmark",
                        tint: .yellow,
                        title: "No School",
                        subtitle: schedule.name ?? "No schedule for this day."
                    )
                } else {
                    TimelineView(.everyMinute) { context in
                        periodList(schedule, now: context.date)
                    }
                }
            } else if isLoading {
                ProgressView()
            } else {
                StatusMessage(
                    symbol: "wifi.exclamationmark",
                    tint: .orange,
                    title: "Unavailable",
                    subtitle: error ?? "Couldn't load this schedule."
                ) {
                    Button("Retry") { Task { await refresh() } }
                        .buttonStyle(.glassProminent)
                        .tint(.orange)
                }
            }
        }
    }

    private func periodList(_ schedule: ScheduleResponse, now: Date) -> some View {
        let currentID = isToday ? currentPeriodID(in: schedule, at: now) : nil

        return ScrollViewReader { proxy in
            List {
                Section {
                    ForEach(schedule.schedule) { period in
                        PeriodRow(
                            period: period,
                            isCurrent: period.id == currentID,
                            isPast: isToday && (period.endDate.map { $0 <= now } ?? false)
                        )
                        .id(period.id)
                        .listRowBackground(
                            RoundedRectangle(cornerRadius: 14)
                                .fill(period.id == currentID ? period.color.opacity(0.28) : Color.gray.opacity(0.18))
                        )
                    }
                } header: {
                    DayHeader(schedule: schedule)
                }
            }
            .refreshable { await refresh() }
            .onAppear {
                // Jump straight to what's happening now.
                if let currentID {
                    proxy.scrollTo(currentID, anchor: .center)
                }
            }
        }
    }

    private func currentPeriodID(in schedule: ScheduleResponse, at now: Date) -> String? {
        schedule.schedule.first { period in
            guard let start = period.startDate, let end = period.endDate else { return false }
            return now >= start && now < end
        }?.id
    }
}

// MARK: - Day Header

private struct DayHeader: View {
    let schedule: ScheduleResponse

    var body: some View {
        HStack(spacing: 6) {
            Text(schedule.title)
                .font(.headline)
                .foregroundStyle(.primary)
                .textCase(nil)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let variant = schedule.variant, !variant.isEmpty {
                Text(variant.capitalized)
                    .font(.caption2.weight(.semibold))
                    .textCase(nil)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.orange.opacity(0.3), in: Capsule())
            }
        }
        .padding(.bottom, 2)
    }
}

// MARK: - Period Row

struct PeriodRow: View {
    let period: Period
    let isCurrent: Bool
    let isPast: Bool

    var body: some View {
        HStack(spacing: 8) {
            Capsule()
                .fill(period.color.gradient)
                .frame(width: 4)
                .padding(.vertical, 2)

            VStack(alignment: .leading, spacing: 2) {
                Text(period.displayName)
                    .font(.system(.body, weight: .semibold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                Text(period.timeRange)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                if let detail = period.detailText {
                    Text(detail)
                        .font(.caption2)
                        .foregroundStyle(period.color)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 0)

            if isCurrent {
                Image(systemName: "bell.fill")
                    .foregroundStyle(period.color)
                    .symbolEffect(.bounce, value: isCurrent)
            } else {
                Text("\(period.durationMinutes)m")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
        .opacity(isPast ? 0.5 : 1)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}

#Preview {
    WatchScheduleView(
        date: .now,
        schedule: ScheduleResponse(
            date: "2026-11-09T00:00:00Z",
            code: "A",
            variant: "late start",
            name: nil,
            schedule: [
                Period(start: "2026-11-09T08:00:00Z", end: "2026-11-09T08:55:00Z", name: "Period 1"),
                Period(start: "2026-11-09T09:00:00Z", end: "2026-11-09T09:55:00Z", name: "Period 2"),
                Period(start: "2026-11-09T12:00:00Z", end: "2026-11-09T12:40:00Z", name: "Lunch"),
                Period(start: "2026-11-09T12:45:00Z", end: "2026-11-09T13:40:00Z", name: "Period 3")
            ]
        ),
        isLoading: false,
        error: nil,
        refresh: {}
    )
}
